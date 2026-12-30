package com.galerima.photobooth

import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbDeviceConnection
import android.hardware.usb.UsbEndpoint
import android.hardware.usb.UsbInterface
import android.hardware.usb.UsbManager
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * Minimal Canon EOS PTP transport used by the kiosk.
 * Target hardware: Canon EOS 1100D (USB VID 04A9 / PID 3217).
 *
 * The class intentionally keeps all camera I/O synchronous. MainActivity runs it on
 * one executor so live-view polling and shutter commands never overlap on USB.
 */
class CanonPtpCamera(
    private val usbManager: UsbManager,
    private val device: UsbDevice,
) {
    companion object {
        private const val PTP_CONTAINER_COMMAND = 1
        private const val PTP_CONTAINER_DATA = 2
        private const val PTP_CONTAINER_RESPONSE = 3

        private const val PTP_RC_OK = 0x2001
        private const val PTP_RC_SESSION_ALREADY_OPEN = 0x201E
        private const val PTP_RC_DEVICE_BUSY = 0x2019

        private const val PTP_OC_OPEN_SESSION = 0x1002
        private const val PTP_OC_CLOSE_SESSION = 0x1003
        private const val PTP_OC_GET_OBJECT_HANDLES = 0x1007
        private const val PTP_OC_GET_OBJECT_INFO = 0x1008
        private const val PTP_OC_GET_OBJECT = 0x1009

        private const val EOS_OC_SET_DEVICE_PROP_VALUE_EX = 0x9110
        private const val EOS_OC_SET_REMOTE_MODE = 0x9114
        private const val EOS_OC_SET_EVENT_MODE = 0x9115
        private const val EOS_OC_GET_EVENT = 0x9116
        private const val EOS_OC_REMOTE_RELEASE_ON = 0x9128
        private const val EOS_OC_REMOTE_RELEASE_OFF = 0x9129
        private const val EOS_OC_INITIATE_VIEWFINDER = 0x9151
        private const val EOS_OC_TERMINATE_VIEWFINDER = 0x9152
        private const val EOS_OC_GET_VIEWFINDER_DATA = 0x9153

        private const val EOS_PROP_EVF_OUTPUT_DEVICE = 0xD1B0
        private const val EOS_PROP_EVF_MODE = 0xD1B1

        private const val PTP_OBJECT_FORMAT_EXIF_JPEG = 0x3801
    }

    val deviceId: Int get() = device.deviceId
    var isOpen: Boolean = false
        private set

    private var connection: UsbDeviceConnection? = null
    private var ptpInterface: UsbInterface? = null
    private var bulkIn: UsbEndpoint? = null
    private var bulkOut: UsbEndpoint? = null
    private var transactionId: Int = 0
    private var liveView = false

    fun open() {
        if (isOpen) return
        if (!usbManager.hasPermission(device)) {
            throw IllegalStateException("Izin USB Canon belum diberikan.")
        }

        val intf = findPtpInterface(device)
            ?: throw IllegalStateException("Interface PTP/Still Image Canon tidak ditemukan.")
        var inEp: UsbEndpoint? = null
        var outEp: UsbEndpoint? = null
        for (i in 0 until intf.endpointCount) {
            val ep = intf.getEndpoint(i)
            if (ep.type != UsbConstants.USB_ENDPOINT_XFER_BULK) continue
            if (ep.direction == UsbConstants.USB_DIR_IN) inEp = ep
            if (ep.direction == UsbConstants.USB_DIR_OUT) outEp = ep
        }
        if (inEp == null || outEp == null) {
            throw IllegalStateException("Endpoint bulk PTP Canon tidak lengkap.")
        }

        val conn = usbManager.openDevice(device)
            ?: throw IllegalStateException("Android gagal membuka USB Canon.")
        if (!conn.claimInterface(intf, true)) {
            conn.close()
            throw IllegalStateException("Interface USB Canon tidak dapat diklaim.")
        }

        connection = conn
        ptpInterface = intf
        bulkIn = inEp
        bulkOut = outEp
        transactionId = 0

        try {
            val openResult = transact(PTP_OC_OPEN_SESSION, intArrayOf(1))
            if (openResult.responseCode != PTP_RC_OK &&
                openResult.responseCode != PTP_RC_SESSION_ALREADY_OPEN
            ) {
                throw ptpError("OpenSession", openResult.responseCode)
            }
            isOpen = true
            ensureRemoteMode()
        } catch (t: Throwable) {
            runCatching { conn.releaseInterface(intf) }
            conn.close()
            connection = null
            ptpInterface = null
            bulkIn = null
            bulkOut = null
            isOpen = false
            throw t
        }
    }

    fun close() {
        if (connection == null) return
        runCatching { if (liveView) stopLiveView() }
        if (isOpen) runCatching { transact(PTP_OC_CLOSE_SESSION) }
        val conn = connection
        val intf = ptpInterface
        if (conn != null && intf != null) runCatching { conn.releaseInterface(intf) }
        runCatching { conn?.close() }
        connection = null
        ptpInterface = null
        bulkIn = null
        bulkOut = null
        liveView = false
        isOpen = false
    }

    fun startLiveView() {
        requireOpen()
        if (liveView) return
        ensureRemoteMode()
        // Canon EOS live-view is controlled with vendor properties and then polled
        // through GetViewFinderData (0x9153).
        setCanonProperty(EOS_PROP_EVF_MODE, 1)
        setCanonProperty(EOS_PROP_EVF_OUTPUT_DEVICE, 2)
        // Some EOS generations require this operation, others return unsupported.
        runCatching { transactExpectOk(EOS_OC_INITIATE_VIEWFINDER, retries = 2) }
        Thread.sleep(350)
        liveView = true
    }

    fun stopLiveView() {
        if (!isOpen) return
        runCatching { transact(EOS_OC_TERMINATE_VIEWFINDER) }
        runCatching { setCanonProperty(EOS_PROP_EVF_OUTPUT_DEVICE, 0) }
        runCatching { setCanonProperty(EOS_PROP_EVF_MODE, 0) }
        liveView = false
    }

    fun getLiveViewJpeg(): ByteArray? {
        requireOpen()
        if (!liveView) startLiveView()

        // Older Canon EOS bodies (including this generation) commonly expect
        // 0x00100000 as the GetViewFinderData selector. A small subset accepts
        // the command without parameters, so keep that as a compatibility
        // fallback instead of hard-failing the kiosk.
        val primary = transact(EOS_OC_GET_VIEWFINDER_DATA, intArrayOf(0x00100000))
        if (primary.responseCode == PTP_RC_DEVICE_BUSY) return null

        val result = if (primary.responseCode == PTP_RC_OK) {
            primary
        } else {
            val fallback = transact(EOS_OC_GET_VIEWFINDER_DATA)
            if (fallback.responseCode == PTP_RC_DEVICE_BUSY) return null
            fallback
        }

        ensureOk("GetViewFinderData", result.responseCode)
        val data = result.data ?: return null
        return extractJpeg(data)
    }

    fun captureToFile(destinationPath: String): String {
        requireOpen()
        ensureRemoteMode()
        val wasLive = liveView
        if (wasLive) stopLiveView()

        try {
            val before = getObjectHandles().toHashSet()

            transactExpectOk(EOS_OC_REMOTE_RELEASE_ON, intArrayOf(1, 0), retries = 4)
            transactExpectOk(EOS_OC_REMOTE_RELEASE_ON, intArrayOf(2, 0), retries = 4)
            Thread.sleep(180)
            runCatching { transactExpectOk(EOS_OC_REMOTE_RELEASE_OFF, intArrayOf(2), retries = 3) }
            runCatching { transactExpectOk(EOS_OC_REMOTE_RELEASE_OFF, intArrayOf(1), retries = 3) }

            val deadline = System.currentTimeMillis() + 30_000L
            var lastError: Throwable? = null
            while (System.currentTimeMillis() < deadline) {
                Thread.sleep(450)
                runCatching { transact(EOS_OC_GET_EVENT) }
                try {
                    val now = getObjectHandles()
                    val newHandles = now.filterNot { before.contains(it) }.asReversed()
                    for (handle in newHandles) {
                        val info = getObjectInfo(handle)
                        val jpeg = info.format == PTP_OBJECT_FORMAT_EXIF_JPEG ||
                            info.filename.endsWith(".jpg", ignoreCase = true) ||
                            info.filename.endsWith(".jpeg", ignoreCase = true)
                        if (!jpeg) continue
                        val bytes = getObject(handle)
                        if (bytes.isEmpty()) continue
                        val file = File(destinationPath)
                        file.parentFile?.mkdirs()
                        file.writeBytes(bytes)
                        return file.absolutePath
                    }
                } catch (t: Throwable) {
                    lastError = t
                }
            }
            throw IllegalStateException(
                "Shutter berhasil dipicu tetapi JPEG baru tidak ditemukan dalam 30 detik. " +
                    "Pastikan SD card terpasang, kamera mode foto, dan Auto power off = Disable.",
                lastError,
            )
        } finally {
            if (wasLive && isOpen) {
                runCatching { startLiveView() }
            }
        }
    }

    private fun ensureRemoteMode() {
        transactExpectOk(EOS_OC_SET_REMOTE_MODE, intArrayOf(1), retries = 4)
        transactExpectOk(EOS_OC_SET_EVENT_MODE, intArrayOf(1), retries = 4)
    }

    private fun setCanonProperty(propertyCode: Int, value: Int) {
        val data = ByteBuffer.allocate(12)
            .order(ByteOrder.LITTLE_ENDIAN)
            .putInt(12)
            .putInt(propertyCode)
            .putInt(value)
            .array()
        transactExpectOk(EOS_OC_SET_DEVICE_PROP_VALUE_EX, dataOut = data, retries = 5)
    }

    private fun getObjectHandles(): List<Int> {
        val result = transactExpectOk(
            PTP_OC_GET_OBJECT_HANDLES,
            intArrayOf(0xFFFFFFFF.toInt(), 0, 0),
            retries = 5,
        )
        val data = result.data ?: return emptyList()
        if (data.size < 4) return emptyList()
        val bb = ByteBuffer.wrap(data).order(ByteOrder.LITTLE_ENDIAN)
        val count = bb.int.coerceAtLeast(0)
        val handles = ArrayList<Int>(count.coerceAtMost(10_000))
        repeat(count) {
            if (bb.remaining() >= 4) handles.add(bb.int)
        }
        return handles
    }

    private fun getObjectInfo(handle: Int): ObjectInfo {
        val result = transactExpectOk(PTP_OC_GET_OBJECT_INFO, intArrayOf(handle), retries = 5)
        val data = result.data ?: throw IllegalStateException("ObjectInfo kosong.")
        if (data.size < 52) return ObjectInfo(0, "")
        val bb = ByteBuffer.wrap(data).order(ByteOrder.LITTLE_ENDIAN)
        bb.int // storage ID
        val format = bb.short.toInt() and 0xFFFF
        val filename = parsePtpString(data, 52)
        return ObjectInfo(format, filename)
    }

    private fun getObject(handle: Int): ByteArray {
        val result = transactExpectOk(PTP_OC_GET_OBJECT, intArrayOf(handle), retries = 5)
        return result.data ?: ByteArray(0)
    }

    private fun transactExpectOk(
        operation: Int,
        params: IntArray = intArrayOf(),
        dataOut: ByteArray? = null,
        retries: Int = 1,
    ): PtpResult {
        var last: PtpResult? = null
        repeat(retries.coerceAtLeast(1)) { attempt ->
            val result = transact(operation, params, dataOut)
            last = result
            if (result.responseCode == PTP_RC_OK) return result
            if (result.responseCode != PTP_RC_DEVICE_BUSY) {
                ensureOk("PTP 0x${operation.toString(16)}", result.responseCode)
            }
            if (attempt < retries - 1) Thread.sleep(180L * (attempt + 1))
        }
        val r = last ?: throw IllegalStateException("PTP transaction gagal.")
        ensureOk("PTP 0x${operation.toString(16)}", r.responseCode)
        return r
    }

    private fun transact(
        operation: Int,
        params: IntArray = intArrayOf(),
        dataOut: ByteArray? = null,
    ): PtpResult {
        val conn = connection ?: throw IllegalStateException("USB Canon belum terbuka.")
        val out = bulkOut ?: throw IllegalStateException("Bulk OUT Canon tidak tersedia.")
        val currentTransaction = transactionId++

        val command = ByteBuffer.allocate(12 + params.size * 4)
            .order(ByteOrder.LITTLE_ENDIAN)
        command.putInt(12 + params.size * 4)
        command.putShort(PTP_CONTAINER_COMMAND.toShort())
        command.putShort(operation.toShort())
        command.putInt(currentTransaction)
        params.forEach { command.putInt(it) }
        writeAll(conn, out, command.array())

        if (dataOut != null) {
            val header = ByteBuffer.allocate(12).order(ByteOrder.LITTLE_ENDIAN)
                .putInt(12 + dataOut.size)
                .putShort(PTP_CONTAINER_DATA.toShort())
                .putShort(operation.toShort())
                .putInt(currentTransaction)
                .array()
            val packet = ByteArray(header.size + dataOut.size)
            System.arraycopy(header, 0, packet, 0, header.size)
            System.arraycopy(dataOut, 0, packet, header.size, dataOut.size)
            writeAll(conn, out, packet)
        }

        var incomingData: ByteArray? = null
        repeat(8) {
            val container = readContainer(conn)
            if (container.transactionId != currentTransaction) {
                return@repeat
            }
            when (container.type) {
                PTP_CONTAINER_DATA -> incomingData = container.payload
                PTP_CONTAINER_RESPONSE -> return PtpResult(container.code, incomingData)
            }
        }
        throw IllegalStateException("Canon tidak mengirim response PTP untuk op 0x${operation.toString(16)}.")
    }

    private fun writeAll(conn: UsbDeviceConnection, endpoint: UsbEndpoint, bytes: ByteArray) {
        var offset = 0
        while (offset < bytes.size) {
            val sent = conn.bulkTransfer(
                endpoint,
                bytes,
                offset,
                bytes.size - offset,
                8_000,
            )
            if (sent <= 0) throw IllegalStateException("USB write Canon timeout/error ($sent).")
            offset += sent
        }
    }

    private fun readContainer(conn: UsbDeviceConnection): PtpContainer {
        val endpoint = bulkIn ?: throw IllegalStateException("Bulk IN Canon tidak tersedia.")
        val output = ByteArrayOutputStream()
        var expected = -1
        val chunk = ByteArray(64 * 1024)

        while (expected < 0 || output.size() < expected) {
            val remaining = if (expected > 0) (expected - output.size()).coerceAtMost(chunk.size) else chunk.size
            val read = conn.bulkTransfer(endpoint, chunk, remaining, 12_000)
            if (read <= 0) throw IllegalStateException("USB read Canon timeout/error ($read).")
            output.write(chunk, 0, read)
            if (expected < 0 && output.size() >= 12) {
                val head = output.toByteArray()
                expected = littleInt(head, 0)
                if (expected < 12 || expected > 128 * 1024 * 1024) {
                    throw IllegalStateException("Panjang container PTP tidak valid: $expected")
                }
            }
        }

        val bytes = output.toByteArray()
        val length = littleInt(bytes, 0)
        val type = littleUShort(bytes, 4)
        val code = littleUShort(bytes, 6)
        val transaction = littleInt(bytes, 8)
        val payload = if (length > 12) bytes.copyOfRange(12, length.coerceAtMost(bytes.size)) else ByteArray(0)
        return PtpContainer(type, code, transaction, payload)
    }

    private fun extractJpeg(data: ByteArray): ByteArray? {
        var start = -1
        var i = 0
        while (i < data.size - 1) {
            if ((data[i].toInt() and 0xFF) == 0xFF && (data[i + 1].toInt() and 0xFF) == 0xD8) {
                start = i
                break
            }
            i++
        }
        if (start < 0) return null
        i = start + 2
        while (i < data.size - 1) {
            if ((data[i].toInt() and 0xFF) == 0xFF && (data[i + 1].toInt() and 0xFF) == 0xD9) {
                return data.copyOfRange(start, i + 2)
            }
            i++
        }
        return null
    }

    private fun parsePtpString(data: ByteArray, offset: Int): String {
        if (offset >= data.size) return ""
        val count = data[offset].toInt() and 0xFF
        if (count <= 1) return ""
        val chars = StringBuilder()
        var p = offset + 1
        repeat(count - 1) {
            if (p + 1 >= data.size) return@repeat
            val ch = ((data[p + 1].toInt() and 0xFF) shl 8) or (data[p].toInt() and 0xFF)
            if (ch != 0) chars.append(ch.toChar())
            p += 2
        }
        return chars.toString()
    }

    private fun littleInt(bytes: ByteArray, offset: Int): Int =
        (bytes[offset].toInt() and 0xFF) or
            ((bytes[offset + 1].toInt() and 0xFF) shl 8) or
            ((bytes[offset + 2].toInt() and 0xFF) shl 16) or
            ((bytes[offset + 3].toInt() and 0xFF) shl 24)

    private fun littleUShort(bytes: ByteArray, offset: Int): Int =
        (bytes[offset].toInt() and 0xFF) or ((bytes[offset + 1].toInt() and 0xFF) shl 8)

    private fun ensureOk(action: String, responseCode: Int) {
        if (responseCode != PTP_RC_OK) throw ptpError(action, responseCode)
    }

    private fun ptpError(action: String, responseCode: Int): IllegalStateException {
        return IllegalStateException(
            "$action gagal. Canon PTP response 0x${responseCode.toString(16).padStart(4, '0')}.",
        )
    }

    private fun requireOpen() {
        if (!isOpen || connection == null) throw IllegalStateException("Canon belum terhubung.")
    }

    private fun findPtpInterface(device: UsbDevice): UsbInterface? {
        for (i in 0 until device.interfaceCount) {
            val intf = device.getInterface(i)
            if (intf.interfaceClass == UsbConstants.USB_CLASS_STILL_IMAGE) return intf
        }
        return null
    }

    private data class PtpContainer(
        val type: Int,
        val code: Int,
        val transactionId: Int,
        val payload: ByteArray,
    )

    private data class PtpResult(val responseCode: Int, val data: ByteArray?)
    private data class ObjectInfo(val format: Int, val filename: String)
}
