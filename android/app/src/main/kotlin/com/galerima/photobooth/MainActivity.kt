package com.galerima.photobooth

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbManager
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.galerima.photobooth/hardware"
        private const val ACTION_USB_PERMISSION = "com.galerima.photobooth.USB_PERMISSION"
        private const val CANON_VENDOR_ID = 0x04A9
        private const val CANON_1100D_PRODUCT_ID = 0x3217
    }

    private lateinit var usbManager: UsbManager
    private val usbExecutor: ExecutorService = Executors.newSingleThreadExecutor()
    private var camera: CanonPtpCamera? = null
    private var pendingConnectResult: MethodChannel.Result? = null
    private var multicastLock: WifiManager.MulticastLock? = null

    private val usbPermissionReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action != ACTION_USB_PERMISSION) return
            val device: UsbDevice? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableExtra(UsbManager.EXTRA_DEVICE, UsbDevice::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(UsbManager.EXTRA_DEVICE)
            }
            val granted = intent.getBooleanExtra(UsbManager.EXTRA_PERMISSION_GRANTED, false)
            val result = pendingConnectResult
            pendingConnectResult = null
            if (!granted || device == null) {
                result?.error("USB_PERMISSION_DENIED", "Izin USB Canon ditolak.", null)
                return
            }
            connectCameraAsync(device, result)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        usbManager = getSystemService(Context.USB_SERVICE) as UsbManager
        val filter = IntentFilter(ACTION_USB_PERMISSION)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(usbPermissionReceiver, filter, RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(usbPermissionReceiver, filter)
        }
        acquireMulticastLock()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result -> handleCall(call, result) }
    }

    private fun handleCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "listCameras" -> result.success(listCameras())
            "listUsbDevices" -> result.success(listUsbDevices())
            "cameraStatus" -> result.success(camera?.isOpen == true)
            "connectCamera" -> connectCamera(result)
            "disconnectCamera" -> runCameraTask(result) {
                camera?.close()
                camera = null
                null
            }
            "startLiveView" -> runCameraTask(result) {
                requireCamera().startLiveView()
                null
            }
            "stopLiveView" -> runCameraTask(result) {
                requireCamera().stopLiveView()
                null
            }
            "getLiveViewFrame" -> runCameraTask(result) {
                requireCamera().getLiveViewJpeg()
            }
            "capturePhoto" -> {
                val destination = call.argument<String>("destinationPath")
                if (destination.isNullOrBlank()) {
                    result.error("INVALID_ARGUMENT", "destinationPath wajib diisi.", null)
                } else {
                    runCameraTask(result) { requireCamera().captureToFile(destination) }
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun connectCamera(result: MethodChannel.Result) {
        if (camera?.isOpen == true) {
            result.success(null)
            return
        }
        val device = findCanon1100D()
        if (device == null) {
            result.error("CAMERA_NOT_FOUND", "Canon EOS 1100D tidak ditemukan di USB.", null)
            return
        }
        if (!usbManager.hasPermission(device)) {
            if (pendingConnectResult != null) {
                result.error("USB_PERMISSION_PENDING", "Permintaan izin USB sedang berlangsung.", null)
                return
            }
            pendingConnectResult = result
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
            val permissionIntent = PendingIntent.getBroadcast(
                this,
                41,
                Intent(ACTION_USB_PERMISSION).setPackage(packageName),
                flags,
            )
            usbManager.requestPermission(device, permissionIntent)
            return
        }
        connectCameraAsync(device, result)
    }

    private fun connectCameraAsync(device: UsbDevice, result: MethodChannel.Result?) {
        usbExecutor.execute {
            try {
                val opened = CanonPtpCamera(usbManager, device)
                opened.open()
                camera?.close()
                camera = opened
                runOnUiThread { result?.success(null) }
            } catch (t: Throwable) {
                runOnUiThread {
                    result?.error("CAMERA_CONNECT_FAILED", t.message ?: t.javaClass.simpleName, null)
                }
            }
        }
    }

    private fun runCameraTask(result: MethodChannel.Result, task: () -> Any?) {
        usbExecutor.execute {
            try {
                val value = task()
                runOnUiThread { result.success(value) }
            } catch (t: Throwable) {
                runOnUiThread {
                    result.error("CAMERA_ERROR", t.message ?: t.javaClass.simpleName, null)
                }
            }
        }
    }

    private fun requireCamera(): CanonPtpCamera {
        return camera?.takeIf { it.isOpen }
            ?: throw IllegalStateException("Canon belum terhubung. Buka Settings lalu Test Camera.")
    }

    private fun findCanon1100D(): UsbDevice? {
        val devices = usbManager.deviceList.values
        return devices.firstOrNull {
            it.vendorId == CANON_VENDOR_ID && it.productId == CANON_1100D_PRODUCT_ID
        } ?: devices.firstOrNull { it.vendorId == CANON_VENDOR_ID && hasStillImageInterface(it) }
    }

    private fun hasStillImageInterface(device: UsbDevice): Boolean {
        for (i in 0 until device.interfaceCount) {
            val intf = device.getInterface(i)
            if (intf.interfaceClass == UsbConstants.USB_CLASS_STILL_IMAGE) return true
        }
        return false
    }

    private fun listCameras(): List<Map<String, Any?>> {
        return usbManager.deviceList.values
            .filter { it.vendorId == CANON_VENDOR_ID && hasStillImageInterface(it) }
            .map { deviceMap(it, camera?.isOpen == true && camera?.deviceId == it.deviceId) }
    }

    private fun listUsbDevices(): List<Map<String, Any?>> {
        return usbManager.deviceList.values.map { device ->
            deviceMap(device, camera?.isOpen == true && camera?.deviceId == device.deviceId)
        }
    }

    private fun deviceMap(device: UsbDevice, connected: Boolean): Map<String, Any?> {
        val product = runCatching { device.productName }.getOrNull()
        val manufacturer = runCatching { device.manufacturerName }.getOrNull()
        val fallback = if (device.vendorId == CANON_VENDOR_ID && device.productId == CANON_1100D_PRODUCT_ID) {
            "Canon EOS 1100D"
        } else {
            "USB ${device.vendorId.toString(16)}:${device.productId.toString(16)}"
        }
        val name = listOfNotNull(manufacturer, product).joinToString(" ").ifBlank { fallback }
        return mapOf(
            "id" to device.deviceName,
            "name" to name,
            "vendorId" to device.vendorId,
            "productId" to device.productId,
            "hasPermission" to usbManager.hasPermission(device),
            "isConnected" to connected,
        )
    }

    private fun acquireMulticastLock() {
        val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager ?: return
        multicastLock = wifi.createMulticastLock("galerima-mdns").apply {
            setReferenceCounted(false)
            runCatching { acquire() }
        }
    }

    override fun onDestroy() {
        runCatching { camera?.close() }
        camera = null
        runCatching { multicastLock?.release() }
        runCatching { unregisterReceiver(usbPermissionReceiver) }
        usbExecutor.shutdownNow()
        super.onDestroy()
    }
}
