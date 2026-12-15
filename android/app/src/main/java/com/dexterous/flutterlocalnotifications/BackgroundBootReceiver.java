package com.dexterous.flutterlocalnotifications;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.util.Log;

/**
 * Does what the plugin's {@link ScheduledNotificationBootReceiver} does, but on a background
 * thread.
 *
 * <p>The plugin re-arms every scheduled reminder on the main thread. Some phones (vivo among
 * them) deliver BOOT_COMPLETED whenever a killed app starts again, so that work held up the
 * first screen by 200–400 ms on every cold start. Re-arming only reads the plugin's saved
 * reminders and sets alarms, so it is safe off the main thread.
 *
 * <p>It lives in the plugin's package because {@code rescheduleNotifications} is
 * package-private; a plugin upgrade that renames it fails the build rather than silently.
 */
public class BackgroundBootReceiver extends BroadcastReceiver {
  private static final String TAG = "BackgroundBootReceiver";

  @Override
  public void onReceive(final Context context, Intent intent) {
    final String action = intent.getAction();
    if (!Intent.ACTION_BOOT_COMPLETED.equals(action)
        && !Intent.ACTION_MY_PACKAGE_REPLACED.equals(action)
        && !"android.intent.action.QUICKBOOT_POWERON".equals(action)
        && !"com.htc.intent.action.QUICKBOOT_POWERON".equals(action)) {
      return;
    }
    final PendingResult pending = goAsync();
    final Context app = context.getApplicationContext();
    new Thread(
            () -> {
              try {
                FlutterLocalNotificationsPlugin.rescheduleNotifications(app);
              } catch (Throwable t) {
                Log.e(TAG, "Rescheduling reminders failed", t);
              } finally {
                pending.finish();
              }
            },
            "ReminderReschedule")
        .start();
  }
}
