import 'package:flutter/widgets.dart';
import 'package:foduu_ecommerce/models/local_notification.dart';
import 'package:foduu_ecommerce/services/local_storage_notification_service.dart';
import 'package:foduu_ecommerce/services/notification_sync_service.dart';
import 'package:get/get.dart';

class NotificationsController extends GetxController {
  final scrollController = ScrollController();

  List<LocalNotification> get notifications =>
      LocalStorageNotificationService.to.notifications.toList(growable: false);

  int get unreadCount => LocalStorageNotificationService.to.getUnreadCount();

  Future<void> onPullToRefresh() async {
    // This app has no verified backend history-list endpoint; reload the
    // persisted notifications instead of presenting a fake network refresh.
    await LocalStorageNotificationService.to.reloadFromStorage();
  }

  Future<void> markAsRead(String id) async {
    await LocalStorageNotificationService.to.markAsRead(id);
    if (Get.isRegistered<NotificationSyncService>()) {
      await NotificationSyncService.to.syncPendingNotifications();
    }
  }

  Future<void> markAllAsRead() async {
    await LocalStorageNotificationService.to.markAllAsRead();
    if (Get.isRegistered<NotificationSyncService>()) {
      await NotificationSyncService.to.syncPendingNotifications();
    }
  }

  @override
  void onClose() {
    scrollController.dispose();
    super.onClose();
  }
}
