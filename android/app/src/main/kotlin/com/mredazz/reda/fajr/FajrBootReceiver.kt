package com.mredazz.reda.fajr

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * المنبهات بتتمسح من النظام لما الموبايل يتقفل أو الوقت يتغيّر، فبنسجّلها
 * من جديد بعد كل حادثة من دول.
 */
class FajrBootReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            -> FajrAlarmScheduler.rescheduleIfEnabled(context)
        }
    }
}
