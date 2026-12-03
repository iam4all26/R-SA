import 'package:flutter/material.dart';

/// Website icons are Bootstrap Icon names (for example "bi-people"). This maps the common ones to Material icons.
IconData biIcon(String name) {
  final n = name.replaceFirst('bi-', '').replaceAll('-fill', '');
  const map = <String, IconData>{
    'speedometer2': Icons.dashboard_outlined, 'speedometer': Icons.dashboard_outlined, 'house': Icons.home_outlined, 'grid': Icons.grid_view,
    'people': Icons.groups_outlined, 'person': Icons.person_outline, 'person-badge': Icons.badge_outlined, 'person-lines': Icons.contacts_outlined,
    'mortarboard': Icons.school_outlined, 'book': Icons.menu_book_outlined, 'journal-text': Icons.article_outlined, 'journal-bookmark': Icons.bookmark_border,
    'journal': Icons.book_outlined, 'calendar': Icons.calendar_today_outlined, 'calendar-check': Icons.event_available_outlined, 'calendar-week': Icons.date_range_outlined,
    'cash-stack': Icons.payments_outlined, 'cash': Icons.payments_outlined, 'wallet2': Icons.account_balance_wallet_outlined, 'credit-card': Icons.credit_card,
    'receipt': Icons.receipt_long_outlined, 'bar-chart': Icons.bar_chart, 'graph-up': Icons.show_chart, 'pie-chart': Icons.pie_chart_outline,
    'gear': Icons.settings_outlined, 'sliders': Icons.tune, 'bell': Icons.notifications_none, 'envelope': Icons.mail_outline, 'chat-dots': Icons.chat_bubble_outline,
    'qr-code-scan': Icons.qr_code_scanner, 'pin-map': Icons.pin_drop_outlined, 'geo-alt': Icons.location_on_outlined, 'bus-front': Icons.directions_bus_outlined,
    'truck': Icons.local_shipping_outlined, 'shield-check': Icons.verified_user_outlined, 'shield': Icons.shield_outlined, 'building': Icons.apartment,
    'collection-play': Icons.video_library_outlined, 'play-circle': Icons.play_circle_outline, 'play': Icons.play_arrow, 'camera-video': Icons.videocam_outlined,
    'folder': Icons.folder_outlined, 'file-earmark-text': Icons.description_outlined, 'clipboard-check': Icons.fact_check_outlined, 'award': Icons.emoji_events_outlined,
    'trophy': Icons.emoji_events_outlined, 'pencil': Icons.edit_outlined, 'box-seam': Icons.inventory_2_outlined, 'basket': Icons.shopping_basket_outlined,
    'clock': Icons.schedule, 'clock-history': Icons.history, 'key': Icons.vpn_key_outlined, 'lock': Icons.lock_outline, 'box-arrow-right': Icons.logout,
    'question-circle': Icons.help_outline, 'info-circle': Icons.info_outline, 'heart-pulse': Icons.monitor_heart_outlined, 'bed': Icons.hotel_outlined,
    'backpack': Icons.backpack_outlined, 'pc-display': Icons.computer_outlined, 'laptop': Icons.laptop, 'wifi': Icons.wifi, 'star': Icons.star_outline,
    'list-check': Icons.checklist, 'list-ul': Icons.list, 'layers': Icons.layers_outlined, 'palette': Icons.palette_outlined, 'camera': Icons.photo_camera_outlined,
  };
  return map[n] ?? Icons.circle_outlined;
}
