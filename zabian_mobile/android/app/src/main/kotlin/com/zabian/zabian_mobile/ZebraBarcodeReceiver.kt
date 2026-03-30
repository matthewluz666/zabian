package com.zabian.zabian_mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class ZebraBarcodeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context?, intent: Intent?) {
        val barcode = intent?.getStringExtra("com.symbol.datawedge.data_string") ?: return
        val type = intent.getStringExtra("com.symbol.datawedge.label_type") ?: "UNKNOWN"
        Log.d("ZebraBarcodeReceiver", "Barcode: $barcode, Type: $type")
    }
}
