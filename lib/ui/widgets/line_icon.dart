import 'package:material_ui/material_ui.dart';

// Ícones de traço da identidade 1.13, numa grade de 24 × 24. As telas continuam pedindo um [IconData]: quem tem
// desenho aqui sai em traço, e quem não tem cai no ícone do Material. Ícone novo entra só nesta lista.

const _photo = 'M4 6h16v12H4zM9 10.5h.01M5 17l5-5 4 4 2-2 3 3';
const _video = 'M4 6h16v12H4zM10 9l5 3-5 3z';
const _document = 'M7 3h7l4 4v14H7zM14 3v4h4M10 12h5M10 16h5';
const _music = 'M15 5v10a3 3 0 1 1-3-3h3M15 5l4 1';
const _apps = 'M5 5h5v5H5zM14 5h5v5h-5zM5 14h5v5H5zM14 14h5v5h-5z';
const _zip = 'M6 3h12v18H6zM11 5h2M11 8h2M11 11h2M10 14h4v3h-4z';
const _trash = 'M5 7h14M9 7V5h6v2M7 7l1 12h8l1-12M10 11v5M14 11v5';
const _download = 'M12 4v11M7 10l5 5 5-5M5 20h14';
const _computer = 'M3 5h18v11H3zM9 20h6M12 16v4';
const _lock = 'M6 10h12v10H6zM9 10V7a3 3 0 0 1 6 0v3M12 14v2';
const _edit = 'M5 19l4-1 10-10-3-3L6 15zM14 6l3 3';
const _signal = 'M5 12a7 7 0 0 1 14 0M8.5 12a3.5 3.5 0 0 1 7 0M12 15v.01';
const _pie = 'M11 4a8 8 0 1 0 9 9h-9zM14 3v7h7a7 7 0 0 0-7-7z';
const _eye = 'M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12M12 9a3 3 0 1 0 0 6a3 3 0 1 0 0-6';
const _clock = 'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M12 8v4l3 2';
const _copy = 'M9 9h10v11H9zM15 9V4H5v11h4';
const _wand = 'M5 19L15 9M13 7l4 4M18 3v4M16 5h4M6 5v3M4.5 6.5h3M19 14v3M17.5 15.5h3';

final Map<IconData, String> _paths = {
  Icons.schedule_rounded: _clock,
  Icons.hourglass_empty_rounded: 'M6 3h12M6 21h12M7 3v3l5 6 5-6V3M7 21v-3l5-6 5 6v3',
  Icons.auto_awesome_mosaic_rounded: 'M4 4h9v9H4zM16 4h4v5h-4zM16 12h4v8h-4zM4 16h9v4H4z',
  Icons.badge_rounded: 'M6 3h12v18H6zM12 8a2.2 2.2 0 1 0 0 4.4a2.2 2.2 0 1 0 0-4.4M8.5 17.5a3.5 3 0 0 1 7 0',
  Icons.blur_on_rounded:
      'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M8 10h.01M12 8h.01M16 10h.01M8 14h.01M12 12h.01M16 14h.01M12 16h.01',
  Icons.face_retouching_off_rounded: 'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M7 9h4v4H7zM13 9h4v4h-4zM9.5 16.5h5',
  Icons.map_rounded: 'M4 6l5-2 6 2 5-2v14l-5 2-6-2-5 2zM9 4v14M15 6v14',
  Icons.payments_rounded: 'M3 6h18v12H3zM12 9.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5M6 9v.01M18 15v.01',
  Icons.person_add_rounded: 'M10 5a3.5 3.5 0 1 0 0 7a3.5 3.5 0 1 0 0-7M3 20a7 6 0 0 1 14 0M19 8v6M16 11h6',
  Icons.phone_rounded: 'M6 3h3l2 5-2.5 1.5a11 11 0 0 0 6 6L16 13l5 2v3a3 3 0 0 1-3 3A15 15 0 0 1 3 6a3 3 0 0 1 3-3z',
  Icons.print_rounded: 'M7 8V3h10v5M5 8h14v9h-3M8 17H5V8M8 14h8v7H8zM16 11h.01',
  Icons.qr_code_scanner_rounded:
      'M4 8V4h4M16 4h4v4M20 16v4h-4M8 20H4v-4M8 8h3v3H8zM13.5 8H16v3M8 13.5h3V16H8M13.5 13.5H16V16h-2.5',
  Icons.sms_rounded: 'M4 5h16v11H9l-5 4zM8.5 10.5h.01M12 10.5h.01M15.5 10.5h.01',
  // Desenhos do quadro aprovado
  Icons.photo_rounded: _photo,
  Icons.image_rounded: _photo,
  Icons.videocam_rounded: _video,
  Icons.movie_rounded: _video,
  Icons.description_rounded: _document,
  Icons.music_note_rounded: _music,
  Icons.android_rounded: _apps,
  Icons.apps_rounded: _apps,
  Icons.folder_zip_rounded: _zip,
  Icons.cleaning_services_rounded: 'M14 4l-4 8M6 13h10l1 7H5zM9 20v-3M13 20v-3',
  Icons.cloud_rounded: 'M7 18a4 4 0 0 1-.5-8 6 6 0 0 1 11.5 1.5A3.5 3.5 0 0 1 17.5 18z',
  Icons.cloud_upload_rounded:
      'M7 18a4 4 0 0 1-.5-8 6 6 0 0 1 11.5 1.5A3.5 3.5 0 0 1 17.5 18zM12 15v-5M9.5 12.5L12 10l2.5 2.5',
  Icons.send_to_mobile_rounded: 'M4 12l16-8-6 16-3-6zM11 13l9-9',
  Icons.edit_note_rounded: _edit,
  Icons.delete_outline_rounded: _trash,
  Icons.delete_rounded: _trash,
  Icons.download_rounded: _download,
  Icons.computer_rounded: _computer,
  Icons.lock_rounded: _lock,
  Icons.widgets_rounded: 'M5 5h5v5H5zM14 5h5v5h-5zM5 14h5v5H5zM16.5 14v5M14 16.5h5',
  Icons.dns_rounded: 'M4 5h16v6H4zM4 13h16v6H4zM8 8h.01M8 16h.01',
  Icons.wifi_rounded: _signal,
  Icons.translate_rounded: 'M4 5h8M8 3v2M6 5c0 4 3 7 6 8M11 5c0 4-3 7-6 8M13 20l4-9 4 9M14.5 17h5',
  Icons.palette_rounded:
      'M12 3a9 9 0 1 0 0 18c1 0 1.5-.7 1.5-1.5S13 18 13 17s.7-1.5 1.5-1.5H17a4 4 0 0 0 4-4C21 6.6 17 3 12 3'
      'M8 10h.01M12 7h.01M16 10h.01',
  Icons.visibility_rounded: _eye,
  Icons.save_alt_rounded: 'M5 4h11l3 3v13H5zM8 4v5h7V4M8 20v-6h8v6',
  Icons.home_rounded: 'M4 11l8-6 8 6v8H4z',
  Icons.folder_rounded: 'M3 8a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z',
  Icons.pie_chart_rounded: 'M12 4a8 8 0 1 0 8 8h-8z',
  Icons.wifi_tethering_rounded: _signal,
  Icons.menu_rounded: 'M4 7h16M4 12h16M4 17h16',
  Icons.search_rounded: 'M11 5a6 6 0 1 0 0 12a6 6 0 1 0 0-12M16 16l4 4',
  Icons.arrow_back_rounded: 'M15 5l-7 7 7 7',
  Icons.close_rounded: 'M6 6l12 12M18 6L6 18',
  Icons.check_rounded: 'M5 12l5 5 9-10',
  Icons.motion_photos_on_rounded: 'M12 8a4 4 0 1 0 0 8a4 4 0 1 0 0-8M12 3.5a8.500 8.500 0 0 1 6 2.500M20.500 12a8.500 8.500 0 0 1-2.500 6M12 20.500a8.500 8.500 0 0 1-6-2.500M3.500 12A8.500 8.500 0 0 1 6 6',
  Icons.download_done_rounded: 'M6 11l4 4 8-9M6 20h12',
  Icons.play_arrow_rounded: 'M8 5l11 7-11 7z',
  Icons.select_all_rounded: 'M4 4h16v16H4zM8 12l3 3 5-6',
  Icons.copy_rounded: 'M8 8h11v11H8zM5 16V5h11',
  Icons.drive_file_move_rounded:
      'M3 8a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM10 13h6M14 11l2 2-2 2',
  Icons.drive_file_rename_outline_rounded: 'M4 20h16M6 16l9-9 3 3-9 9H6z',
  Icons.open_in_new_rounded: 'M14 4h6v6M20 4l-9 9M18 14v6H4V6h6',
  Icons.share_rounded: 'M4 10a2 2 0 1 0 0 4a2 2 0 1 0 0-4M16 4a2 2 0 1 0 0 4a2 2 0 1 0 0-4M16 16a2 2 0 1 0 0 4a2 2 0 1 0 0-4M6 11l8-4M6 13l8 4',
  Icons.info_outline_rounded: 'M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18M12 11v6M12 7.5h.01',
  Icons.sell_rounded: 'M4 4h8l8 8-8 8-8-8zM8.5 8.5h.01',
  Icons.label_off_rounded: 'M4 9v3l8 8 3.5-3.5M8 4h4l8 8-1.5 1.5M4 4l16 16',
  Icons.add_rounded: 'M12 5v14M5 12h14',
  Icons.refresh_rounded: 'M20 12a8 8 0 0 1-16 0a8 8 0 0 1 13.7-5.6M20 4v4h-4',
  Icons.smartphone_rounded: 'M7 3h10v18H7zM11 18h2',
  Icons.sd_card_rounded: 'M7 3h8l4 4v14H7zM10 6v3M13 6v3',
  Icons.chevron_right_rounded: 'M9 6l6 6-6 6',
  Icons.language_rounded: 'M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18M3 12h18M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18',
  Icons.chat_rounded: 'M5 18l1.5-3.5A7 7 0 1 1 9 18z',
  Icons.info_rounded: 'M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18M12 11v6M12 7.5h.01',
  Icons.play_circle_rounded: _video,
  Icons.shield_rounded: _lock,
  Icons.tune_rounded: 'M12 9a3 3 0 1 0 0 6a3 3 0 1 0 0-6M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9l2.1 2.1M17 17l2.1 2.1M4.9 19.1L7 17M17 7l2.1-2.1',
  // Mesma linguagem, para o que o quadro não mostra
  Icons.folder_open_rounded: 'M3 8a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z',
  Icons.folder_special_rounded: 'M3 8a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM12 10l1 2 2 .3-1.5 1.4.4 2.1-1.9-1-1.9 1 .4-2.1L9 12.3l2-.3z',
  Icons.folder_zip_outlined: 'M6 3h12v18H6zM11 5h2M11 8h2M11 11h2M10 14h4v3h-4z',
  Icons.drive_folder_upload_rounded:
      'M3 8a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM12 16v-5M9.5 13L12 10.5l2.5 2.5',
  Icons.error_outline_rounded: 'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M12 8v5M12 16h.01',
  Icons.error_rounded: 'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M12 8v5M12 16h.01',
  Icons.warning_amber_rounded: 'M12 4l9 16H3zM12 10v4M12 17h.01',
  Icons.gpp_bad_rounded: 'M12 3l7 3v5c0 5-3 8-7 10-4-2-7-5-7-10V6zM9.5 9.5l5 5M14.5 9.5l-5 5',
  Icons.check_circle_rounded: 'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M8.5 12l2.5 2.5 4.5-5',
  Icons.check_circle_outline_rounded: 'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M8.5 12l2.5 2.5 4.5-5',
  Icons.verified_rounded: 'M12 3l7 3v5c0 5-3 8-7 10-4-2-7-5-7-10V6zM9 11.5l2 2 4-4',
  Icons.cancel_rounded: 'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M9 9l6 6M15 9l-6 6',
  Icons.lock_open_rounded: 'M6 10h12v10H6zM12 14v2M9 10V7a3 3 0 0 1 5.8-1',
  Icons.password_rounded: 'M4 7h16v10H4zM8 12h.01M12 12h.01M16 12h.01',
  Icons.key_rounded: 'M8 12a3.5 3.5 0 1 0 0 .01M11 14h9M17 14v3M20 14v2',
  Icons.lock_person_rounded: 'M6 10h12v10H6zM12 14v2M9 10V7a3 3 0 0 1 6 0v3',
  Icons.fingerprint_rounded:
      'M6 12a6 6 0 0 1 12 0v2M9 20a14 14 0 0 0 0-8a3 3 0 0 1 6 0c0 3 0 5-1 8M12 12c0 3 0 5-1 8M5 16c.6-1 1-2 1-4',
  Icons.fingerprint_outlined:
      'M6 12a6 6 0 0 1 12 0v2M9 20a14 14 0 0 0 0-8a3 3 0 0 1 6 0c0 3 0 5-1 8M12 12c0 3 0 5-1 8M5 16c.6-1 1-2 1-4',
  Icons.shield_outlined: 'M12 3l7 3v5c0 5-3 8-7 10-4-2-7-5-7-10V6z',
  Icons.add_moderator_rounded: 'M12 3l7 3v5c0 5-3 8-7 10-4-2-7-5-7-10V6zM12 8.5v6M9 11.5h6',
  Icons.restart_alt_rounded: 'M4 12a8 8 0 0 0 16 0a8 8 0 0 0-13.7-5.6M4 4v4h4',
  Icons.restore_rounded: 'M4 12a8 8 0 0 0 16 0a8 8 0 0 0-13.7-5.6M4 4v4h4M12 8v4l3 2',
  Icons.settings_backup_restore_rounded: 'M4 12a8 8 0 0 0 16 0a8 8 0 0 0-13.7-5.6M4 4v4h4M12 12h.01',
  Icons.update_rounded: 'M20 12a8 8 0 0 1-16 0a8 8 0 0 1 13.7-5.6M20 4v4h-4M12 8v4l3 2',
  Icons.sync_rounded: 'M5 11a7 7 0 0 1 12-4l2 2M19 5v4h-4M19 13a7 7 0 0 1-12 4l-2-2M5 19v-4h4',
  Icons.history_toggle_off_rounded: 'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M12 8v4l3 2',
  Icons.expand_more_rounded: 'M6 9l6 6 6-6',
  Icons.expand_less_rounded: 'M6 15l6-6 6 6',
  Icons.keyboard_arrow_down_rounded: 'M6 9l6 6 6-6',
  Icons.keyboard_arrow_up_rounded: 'M6 15l6-6 6 6',
  Icons.keyboard_arrow_left_rounded: 'M15 6l-6 6 6 6',
  Icons.keyboard_arrow_right_rounded: 'M9 6l6 6-6 6',
  Icons.chevron_left_rounded: 'M15 6l-6 6 6 6',
  Icons.arrow_forward_rounded: 'M9 5l7 7-7 7',
  Icons.arrow_upward_rounded: 'M12 19V5M6 11l6-6 6 6',
  Icons.first_page_rounded: 'M17 6l-6 6 6 6M7 6v12',
  Icons.manage_search_rounded: 'M4 6h6M4 11h4M4 16h6M14 6a4.5 4.5 0 1 0 0 9a4.5 4.5 0 1 0 0-9M17.5 14l3.5 4',
  Icons.find_in_page_rounded: 'M7 3h7l4 4v14H7zM14 3v4h4M11.5 10a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5M13.5 14.5l2 2.5',
  Icons.find_replace_rounded: 'M11 5a6 6 0 1 0 0 12a6 6 0 1 0 0-12M16 16l4 4M8.5 11h5M11.5 9l2 2-2 2',
  Icons.search_off_rounded: 'M11 5a6 6 0 1 0 0 12a6 6 0 1 0 0-12M16 16l4 4M9 9l4 4M13 9l-4 4',
  Icons.travel_explore_rounded: 'M11 5a6 6 0 1 0 0 12a6 6 0 1 0 0-12M16 16l4 4M5 11h12',
  Icons.push_pin_rounded: 'M9 4h6l-1 6 3 3H7l3-3zM12 13v7',
  Icons.push_pin_outlined: 'M9 4h6l-1 6 3 3H7l3-3zM12 13v7',
  Icons.undo_rounded: 'M8 6L4 10l4 4M4 10h10a5 5 0 0 1 0 10h-3',
  Icons.redo_rounded: 'M16 6l4 4-4 4M20 10H10a5 5 0 0 0 0 10h3',
  Icons.upload_rounded: 'M12 15V4M7 9l5-5 5 5M5 20h14',
  Icons.file_download_rounded: 'M12 4v11M7 10l5 5 5-5M5 20h14',
  Icons.upload_file_rounded: 'M7 3h7l4 4v14H7zM14 3v4h4M12 17v-6M9.5 13.5L12 11l2.5 2.5',
  Icons.move_up_rounded: 'M12 19V7M7 12l5-5 5 5M5 4h14',
  Icons.move_down_rounded: 'M12 5v12M7 12l5 5 5-5M5 20h14',
  Icons.favorite_rounded: 'M12 19l-7-7a4.2 4.2 0 0 1 7-4.5A4.2 4.2 0 0 1 19 12z',
  Icons.favorite_border_rounded: 'M12 19l-7-7a4.2 4.2 0 0 1 7-4.5A4.2 4.2 0 0 1 19 12z',
  Icons.star_outline_rounded: 'M12 4l2.5 5 5.5.8-4 3.9.9 5.5-4.9-2.6-4.9 2.6.9-5.5-4-3.9 5.5-.8z',
  Icons.radio_button_checked_rounded: 'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M12 10a2 2 0 1 0 0 4a2 2 0 1 0 0-4',
  Icons.radio_button_off_rounded: 'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16',
  Icons.install_mobile_rounded: 'M7 3h10v18H7zM11 18h2M12 7v6M9.5 10.5L12 13l2.5-2.5',
  Icons.phone_android_rounded: 'M7 3h10v18H7zM11 18h2',
  Icons.phonelink_rounded: 'M3 5h15v4M3 5v10h9M14 9h7v11h-7z',
  Icons.add_to_home_screen_rounded: 'M7 3h10v18H7zM11 18h2M10 13l4-4M11 9h3v3',
  Icons.developer_mode_rounded: 'M8 7V3h8v4M8 17v4h8v-4M9 9l-3 3 3 3M15 9l3 3-3 3',
  Icons.screen_rotation_rounded: 'M8 4l12 12-4 4L4 8zM15 3a7 7 0 0 1 6 6M9 21a7 7 0 0 1-6-6',
  Icons.screenshot_rounded: 'M7 3h10v18H7zM11 18h2M10 9V7h2M14 13v2h-2',
  Icons.screenshot_monitor_rounded: 'M3 5h18v11H3zM9 20h6M7 10V8h2M17 11v2h-2',
  Icons.playlist_play_rounded: 'M4 6h12M4 11h12M4 16h7M15 14l5 3-5 3z',
  Icons.playlist_add_rounded: 'M4 6h12M4 11h12M4 16h6M17 13v7M13.5 16.5h7',
  Icons.queue_music_rounded: 'M4 6h9M4 11h9M4 16h5M17 6v10a2.5 2.5 0 1 1-2.5-2.5H17',
  Icons.library_music_rounded: 'M4 6h9M4 11h9M4 16h5M17 6v10a2.5 2.5 0 1 1-2.5-2.5H17',
  Icons.library_music_outlined: 'M4 6h9M4 11h9M4 16h5M17 6v10a2.5 2.5 0 1 1-2.5-2.5H17',
  Icons.format_list_numbered_rounded: 'M9 6h11M9 12h11M9 18h11M4 5v3M4 11h1.5L4 14h1.5M4 17h1.5v3H4',
  Icons.list_rounded: 'M9 6h11M9 12h11M9 18h11M4 6h.01M4 12h.01M4 18h.01',
  Icons.toc_rounded: 'M9 6h11M9 12h11M9 18h11M4 6h.01M4 12h.01M4 18h.01',
  Icons.headphones_rounded: 'M4 14v-2a8 8 0 0 1 16 0v2M4 14h3v6H4zM17 14h3v6h-3z',
  Icons.album_rounded: 'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M12 10a2 2 0 1 0 0 4a2 2 0 1 0 0-4',
  Icons.difference_rounded: 'M7 3h7l4 4v14H7zM14 3v4h4M12 9v5M9.5 11.5h5M9.5 17h5',
  Icons.compare_arrows_rounded: 'M4 8h13M14 5l3 3-3 3M20 16H7M10 13l-3 3 3 3',
  Icons.splitscreen_rounded: 'M4 5h16v14H4zM12 5v14',
  Icons.compress_rounded: 'M4 9h5V4M20 9h-5V4M4 15h5v5M20 15h-5v5',
  Icons.file_upload_outlined: 'M6 3h8l4 4v14H6zM12 17V10M9 13l3-3 3 3',
  Icons.swap_horiz_rounded: 'M4 8h13M14 5l3 3-3 3M20 16H7M10 13l-3 3 3 3',
  Icons.compare_rounded: 'M4 6h6v12H4zM14 6h6v12h-6zM12 3v18',
  Icons.merge_rounded: 'M12 20v-7L6 6M12 13l6-7',
  Icons.account_tree_rounded: 'M9 4h6v5H9zM4 15h6v5H4zM14 15h6v5h-6zM12 9v3M7 15v-3h10v3',
  Icons.low_priority_rounded: 'M13 6h7M13 11h7M13 16h7M9 6a5 5 0 1 0 0 10M7 13l3 3-3 3',
  Icons.ring_volume_rounded: 'M6 16v-5a6 6 0 0 1 12 0v5l2 2H4zM10 21h4',
  Icons.notifications_rounded: 'M6 16v-5a6 6 0 0 1 12 0v5l2 2H4zM10 21h4',
  Icons.alarm_rounded: 'M12 6a7 7 0 1 0 0 14a7 7 0 1 0 0-14M12 9.5V13l2.5 1.5M4 6l3-2.5M20 6l-3-2.5',
  Icons.save_rounded: 'M5 4h11l3 3v13H5zM8 4v5h7V4M8 20v-6h8v6',
  Icons.save_as_rounded: 'M5 4h11l3 3v13H5zM8 4v5h7V4M8 20v-6h8v6',
  Icons.speed_rounded: 'M5 18a8.5 8.5 0 1 1 14 0M12 14l4-5',
  Icons.delete_forever_rounded: 'M5 7h14M9 7V5h6v2M7 7l1 12h8l1-12M10 11l4 5M14 11l-4 5',
  Icons.auto_delete_rounded: 'M4 7h12M8 7V5h4v2M6 7l1 12h4M16 12a4 4 0 1 0 0 8a4 4 0 1 0 0-8M16 14v2l1.5 1',
  Icons.calendar_today_rounded: 'M5 6h14v14H5zM5 10h14M9 4v4M15 4v4',
  Icons.open_in_full_rounded: 'M20 14v6h-6M20 20l-7-7M4 10V4h6M4 4l7 7',
  Icons.copy_all_rounded: 'M8 8h12v12H8zM4 16V4h12',
  Icons.format_shapes_rounded: 'M4 8V4h4M16 4h4v4M20 16v4h-4M8 20H4v-4M8 10V9h8v1M12 9v7', // copiar texto da foto
  Icons.receipt_long_rounded: 'M4 6v12M7 6v12M11 6v12M14 6v12M17 6v12M20 6v12',
  Icons.call_rounded:
      'M6 4h4l1.5 4.5-2.5 1.5a10 10 0 0 0 5 5l1.5-2.5L20 14v4a2 2 0 0 1-2 2A14 14 0 0 1 4 6a2 2 0 0 1 2-2z',
  Icons.mail_rounded: 'M4 6h16v12H4zM4 7l8 6 8-6',
  Icons.dashboard_customize_rounded: 'M4 5h7v5H4zM13 5h7v5h-7zM4 14h7v5H4zM13 14h7v5h-7z', // painel rápido
  Icons.image_search_rounded:
      'M20 10V6H4v12h6M5 17l5-5 1.5 1.5M16 12a3.5 3.5 0 1 0 0 7a3.5 3.5 0 1 0 0-7M18.6 18.1L21 20.5',
  Icons.document_scanner_rounded: 'M4 8V4h4M16 4h4v4M20 16v4h-4M8 20H4v-4M4 12h16',
  Icons.bolt_rounded: 'M13 3L6 13h5l-1 8 7-10h-5z',
  Icons.rotate_right_rounded: 'M19 8a8 8 0 1 0 1 5M20 4v5h-5',
  Icons.rotate_left_rounded: 'M5 8a8 8 0 1 1-1 5M4 4v5h5',
  Icons.drag_handle_rounded: 'M5 9h14M5 15h14',
  Icons.photo_camera_rounded: 'M4 8h4l1.5-2.5h5L16 8h4v11H4zM12 10a3 3 0 1 0 0 6a3 3 0 1 0 0-6',
  Icons.photo_album_rounded: 'M6 3h12v18H6zM6 16l4-4 3 3 2-2 3 3',
  Icons.photo_album_outlined: 'M6 3h12v18H6zM6 16l4-4 3 3 2-2 3 3',
  Icons.broken_image_rounded: 'M4 6h16v12H4zM5 17l5-5 4 4M14 9l4 4M18 9l-4 4',
  Icons.broken_image_outlined: 'M4 6h16v12H4zM5 17l5-5 4 4M14 9l4 4M18 9l-4 4',
  Icons.hide_image_rounded: 'M4 6h16v12H4zM4 20L20 4',
  Icons.wallpaper_rounded: 'M4 6h16v12H4zM5 17l5-5 4 4 2-2 3 3',
  Icons.movie_outlined: 'M4 6h16v12H4zM10 9l5 3-5 3z',
  Icons.slideshow_rounded: 'M4 6h16v12H4zM10 9l5 3-5 3z',
  Icons.videocam_off_rounded: 'M4 6h16v12H4zM4 20L20 4',
  Icons.emoji_emotions_rounded: 'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M9 10h.01M15 10h.01M8.5 14a4 4 0 0 0 7 0',
  Icons.emoji_emotions_outlined: 'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M9 10h.01M15 10h.01M8.5 14a4 4 0 0 0 7 0',
  Icons.person_rounded: 'M12 5a3.5 3.5 0 1 0 0 7a3.5 3.5 0 1 0 0-7M5 20a7 7 0 0 1 14 0',
  Icons.person_pin_rounded: 'M12 5a3.5 3.5 0 1 0 0 7a3.5 3.5 0 1 0 0-7M5 20a7 7 0 0 1 14 0',
  Icons.dashboard_rounded: 'M4 4h7v9H4zM13 4h7v5h-7zM4 15h7v5H4zM13 11h7v9h-7z',
  Icons.category_rounded: 'M12 4l4 6H8zM5 14h6v6H5zM16.5 14a3 3 0 1 0 0 6a3 3 0 1 0 0-6',
  Icons.rule_rounded: 'M4 7l2 2 4-4M4 16l2 2 4-4M13 7h7M13 17h7',
  Icons.fact_check_rounded: 'M4 5h16v14H4zM7 10h4M7 14h4M13.5 12l1.8 1.8 3-3.3',
  Icons.library_add_rounded: 'M8 4h12v12H8zM4 8v12h12M14 7v6M11 10h6',
  Icons.library_add_check_rounded: 'M8 4h12v12H8zM4 8v12h12M11 10l2 2 4-4',
  Icons.deselect_rounded: 'M4 4h16v16H4zM8 12h8',
  Icons.clear_all_rounded: 'M8 7h12M6 12h12M4 17h12',
  Icons.filter_none_rounded: 'M8 4h12v12H8zM4 8v12h12',
  Icons.unarchive_rounded: 'M4 5h16v4H4zM5 9v11h14V9M12 18v-6M9.5 14.5L12 12l2.5 2.5',
  Icons.inventory_2_rounded: 'M4 5h16v4H4zM5 9v11h14V9M10 13h4',
  Icons.inbox_rounded: 'M4 5h16v14H4zM4 14h5l1.5 2h3L15 14h5',
  Icons.move_to_inbox_rounded: 'M4 5h16v14H4zM4 14h5l1.5 2h3L15 14h5M12 7v5M10 10.5l2 2 2-2',
  Icons.system_update_rounded: 'M7 3h10v18H7zM11 18h2M12 7v6M9.5 10.5L12 13l2.5-2.5',
  Icons.memory_rounded: 'M7 7h10v10H7zM10 10h4v4h-4zM10 4v3M14 4v3M10 17v3M14 17v3M4 10h3M4 14h3M17 10h3M17 14h3',
  Icons.storage_rounded: 'M4 5h16v6H4zM4 13h16v6H4zM8 8h.01M8 16h.01',
  Icons.data_usage_rounded: 'M12 4a8 8 0 1 0 8 8h-4a4 4 0 1 1-4-4z',
  Icons.usb_rounded: 'M12 20V4M9.5 6.5L12 4l2.5 2.5M12 16l-5-3v-3M12 14l5-3V8M10 20h4',
  Icons.bluetooth_rounded: 'M7 8l10 8-5 4V4l5 4-10 8',
  Icons.battery_saver_rounded: 'M7 6h10v15H7zM10 6V3h4v3M12 11v5M9.5 13.5h5',
  Icons.format_size_rounded: 'M4 7V5h11v2M9.5 5v14M7.5 19h4M15 12v-1h6v1M18 11v8',
  Icons.text_fields_rounded: 'M5 6V5h14v1M12 5v14M9 19h6',
  Icons.title_rounded: 'M5 6V5h14v1M12 5v14M9 19h6',
  Icons.text_decrease_rounded: 'M3 18l5-12 5 12M4.7 14h6.6M15 12h6',
  Icons.text_increase_rounded: 'M3 18l5-12 5 12M4.7 14h6.6M15 12h6M18 9v6',
  Icons.wrap_text_rounded: 'M4 6h16M4 12h13a3 3 0 0 1 0 6h-4M15 16l-2 2 2 2M4 18h5',
  Icons.notes_rounded: 'M4 7h16M4 12h16M4 17h10',
  Icons.text_snippet_rounded: 'M7 3h7l4 4v14H7zM14 3v4h4M10 12h5M10 16h5',
  Icons.insert_drive_file_outlined: 'M7 3h7l4 4v14H7zM14 3v4h4',
  Icons.description_outlined: 'M7 3h7l4 4v14H7zM14 3v4h4M10 12h5M10 16h5',
  Icons.file_open_rounded: 'M7 3h7l4 4v14H7zM14 3v4h4M10 16l4-4M11 12h3v3',
  Icons.data_object_rounded: 'M9 5c-3 0-1 6-4 7 3 1 1 7 4 7M15 5c3 0 1 6 4 7-3 1-1 7-4 7',
  Icons.code_off_rounded: 'M9 7l-5 5 5 5M15 7l5 5-5 5M6 20L18 4',
  Icons.keyboard_rounded: 'M3 7h18v10H3zM7 10h.01M11 10h.01M15 10h.01M8 14h8',
  Icons.keyboard_return_rounded: 'M19 6v6H6M10 8l-4 4 4 4',
  Icons.keyboard_tab_rounded: 'M4 12h12M12 8l4 4-4 4M20 6v12',
  Icons.terminal_rounded: 'M4 5h16v14H4zM7 9l3 3-3 3M12 15h5',
  Icons.grid_on_rounded: 'M4 4h16v16H4zM4 9.3h16M4 14.7h16M9.3 4v16M14.7 4v16',
  Icons.view_headline_rounded: 'M4 6h16M4 10h16M4 14h16M4 18h16',
  Icons.view_module_rounded: 'M4 5h16v14H4zM4 12h16M12 5v14',
  Icons.sort_rounded: 'M4 7h16M4 12h11M4 17h6',
  Icons.straighten_rounded: 'M3 8h18v8H3zM7 8v3M11 8v4M15 8v3M18 8v3',
  Icons.linear_scale_rounded: 'M4 12h16M4 9v6M12 9v6M20 9v6',
  Icons.aspect_ratio_rounded: 'M3 5h18v14H3zM7 12V9h3M17 12v3h-3',
  Icons.crop_rounded: 'M7 3v14h14M3 7h14v14',
  Icons.edit_rounded: 'M5 19l4-1 10-10-3-3L6 15zM14 6l3 3',
  Icons.brush_rounded: 'M19 4l-9 9 2 2 8-10zM10 13c-3 0-3 3-5 6 4 0 7 0 7-4',
  Icons.healing_rounded: 'M8 4l12 12-4 4L4 8zM12 10h.01M10 12h.01M14 12h.01M12 14h.01',
  Icons.lightbulb_outline_rounded: 'M9 17a6 6 0 1 1 6 0zM10 20h4',
  Icons.light_mode_rounded: 'M12 8a4 4 0 1 0 0 8a4 4 0 1 0 0-8M12 2.5v2.5M12 19v2.5M2.5 12H5M19 12h2.5M5.3 5.3L7 7M17 17l1.7 1.7M5.3 18.7L7 17M17 7l1.7-1.7',
  Icons.dark_mode_rounded: 'M19 14.5A8 8 0 0 1 9.5 5a7.5 7.5 0 1 0 9.5 9.5z',
  Icons.brightness_auto_rounded: 'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M9 15l3-7 3 7M10 13h4',
  Icons.event_rounded: 'M5 6h14v14H5zM5 10h14M9 3v4M15 3v4',
  Icons.location_on_rounded: 'M12 21c-4-5-6-8-6-11a6 6 0 0 1 12 0c0 3-2 6-6 11M12 8a2 2 0 1 0 0 4a2 2 0 1 0 0-4',
  Icons.open_in_browser_rounded: 'M4 5h16v12h-4M4 5v12h4M12 20v-8M9 14.5l3-3 3 3',
  Icons.content_paste_go_rounded: 'M9 5H6v15h6M15 5h3v5M9 3.5h6v3H9zM14 16h7M18 13l3 3-3 3',
  Icons.send_rounded: 'M4 12l16-8-6 16-3-6zM11 13l9-9',
  Icons.forward_rounded: 'M13 6l6 6-6 6M19 12H5',
  // O balão do WhatsApp.
  Icons.perm_phone_msg_rounded: 'M12 4a8 8 0 0 0-6.900 12L4 20l4.200-1.100A8 8 0 1 0 12 4M9 8.500c-.3 3.500 3 6.800 6.500 6.500l.5-1.800-2-.9-1 .8c-1-.5-1.800-1.300-2.200-2.200l.8-1-.9-2z',
  Icons.stop_rounded: 'M7 7h10v10H7z',
  Icons.pause_rounded: 'M9 6v12M15 6v12',
  Icons.forum_rounded: 'M4 5h12v8H8l-4 3zM10 16h6l4 3V9',
  Icons.qr_code_2_rounded: 'M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h2v2M20 14v2M14 20h2M18 18h2v2',
  // As caixas do Dropbox.
  Icons.cloud_circle_rounded: 'M7.5 4L3 7l4.5 3L12 7zM16.5 4L12 7l4.5 3L21 7zM7.5 10L3 13l4.5 3 4.500-3zM16.5 10L12 13l4.5 3 4.500-3zM7.5 18.500l4.500 2.500 4.500-2.500',
  Icons.cloud_off_rounded: 'M7 18a4 4 0 0 1-.5-8 6 6 0 0 1 11.5 1.5A3.5 3.5 0 0 1 17.5 18zM4 20L20 4',
  Icons.cloud_sync_rounded: 'M7 18a4 4 0 0 1-.5-8 6 6 0 0 1 11.5 1.5A3.5 3.5 0 0 1 17.5 18zM9.5 14a2.5 2.5 0 0 1 5-1M14.5 14a2.5 2.5 0 0 1-5 1',
  Icons.backup_rounded:
      'M7 18a4 4 0 0 1-.5-8 6 6 0 0 1 11.5 1.5A3.5 3.5 0 0 1 17.5 18zM12 15v-5M9.5 12.5L12 10l2.5 2.5',
  Icons.add_to_drive_rounded: 'M7 18a4 4 0 0 1-.5-8 6 6 0 0 1 11.5 1.5A3.5 3.5 0 0 1 17.5 18zM12 10.5v5M9.5 13h5',
  Icons.wifi_off_rounded: 'M5 12a7 7 0 0 1 14 0M8.5 12a3.5 3.5 0 0 1 7 0M12 15v.01M4 20L20 4',
  Icons.tv_rounded: 'M3 5h18v12H3zM8 20h8',
  Icons.tv_off_rounded: 'M3 5h18v12H3zM8 20h8M4 21L20 3',
  Icons.cast_connected_rounded: 'M4 9V6h16v12h-6M4 12a6 6 0 0 1 6 6M4 15a3 3 0 0 1 3 3M4 18v.01',
  Icons.dialpad_rounded: 'M6 5h.01M12 5h.01M18 5h.01M6 11h.01M12 11h.01M18 11h.01M6 17h.01M12 17h.01M18 17h.01',
  Icons.gavel_rounded: 'M13 4l6 6M10 7l6 6M11.5 5.5l-3 3M17.5 11.5l-3 3M12 11l-7 7M4 21h9',
  Icons.bug_report_rounded:
      'M8 9h8v6a4 4 0 0 1-8 0zM9.5 9a2.5 2.5 0 0 1 5 0M4 12h4M16 12h4M5 19l3-2M19 19l-3-2M5 7l3 2M19 7l-3 2',
  Icons.hourglass_top_rounded: 'M7 3h10M7 21h10M8 3c0 5 3 6 4 9-1 3-4 4-4 9M16 3c0 5-3 6-4 9 1 3 4 4 4 9',
  Icons.mic_rounded: 'M10 4h4v9h-4zM6 11a6 6 0 0 0 12 0M12 17v4',
  Icons.podcasts_rounded: 'M12 9a2 2 0 1 0 0 4a2 2 0 1 0 0-4M12 13v7M7 16a6.5 6.5 0 1 1 10 0',
  Icons.subtitles_rounded: 'M3 6h18v12H3zM6 14h5M13 14h5M6 10h3M11 10h7',
  Icons.zoom_in_rounded: 'M11 5a6 6 0 1 0 0 12a6 6 0 1 0 0-12M16 16l4 4M11 8.5v5M8.5 11h5',
  Icons.zoom_out_rounded: 'M11 5a6 6 0 1 0 0 12a6 6 0 1 0 0-12M16 16l4 4M8.5 11h5',
  Icons.remove_rounded: 'M5 12h14',
  Icons.cleaning_services_outlined: 'M14 4l-4 8M6 13h10l1 7H5zM9 20v-3M13 20v-3',
  Icons.more_horiz_rounded: 'M6 12h.01M12 12h.01M18 12h.01',
  Icons.content_cut_rounded:
      'M7 4l8 12M17 4L9 16M8 15a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5M16 15a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5',
  Icons.link_rounded: 'M10 14l4-4M8.5 11.5L6 14a3 3 0 0 0 4 4l2.5-2.5M15.5 12.5L18 10a3 3 0 0 0-4-4l-2.5 2.5',
  Icons.visibility_off_rounded: 'M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12M4 20L20 4',
  Icons.tab_rounded: 'M4 5h16v14H4zM12 5v4h8',
  Icons.create_new_folder_rounded:
      'M3 8a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM12 10.5v5M9.5 13h5',
  Icons.note_add_rounded: 'M7 3h7l4 4v14H7zM14 3v4h4M12 10.5v6M9 13.5h6',
  Icons.code_rounded: 'M9 7l-5 5 5 5M15 7l5 5-5 5',
  Icons.insert_drive_file_rounded: 'M7 3h7l4 4v14H7zM14 3v4h4',
  Icons.picture_as_pdf_rounded: _document,
  Icons.history_rounded: _clock,
  Icons.burst_mode_rounded: 'M8 4h12v11H8zM10 13l3-3 2.5 2.5L18 10M16 19H4V8',
  Icons.layers_clear_rounded: 'M12 4l8 4.5-8 4.5-8-4.5zM4 13l8 4.5 8-4.5',
  Icons.delete_sweep_rounded: _trash,
  Icons.view_list_rounded: 'M4 6h16M4 12h16M4 18h16',
  Icons.grid_view_rounded: _apps,
  Icons.donut_large_rounded: _pie,
  Icons.folder_copy_rounded: 'M7 8V6h4l1.5 1.5H20V15h-2M4 9h4l1.5 1.5H17V19H4z',
  Icons.file_copy_rounded: _copy,
  Icons.sd_card_alert_rounded: 'M7 3h7l4 4v14H7zM14 3v4h4M12 10v7M9.5 14.5L12 17l2.5-2.5',
  Icons.radar_rounded: 'M12 4a8 8 0 1 0 8 8M12 8a4 4 0 1 0 4 4M12 12l6-6',
  Icons.live_tv_rounded: 'M4 8h16v11H4zM8 4l4 4 4-4M10.5 11l4 2.5-4 2.5z',
  Icons.cast_rounded: 'M4 9V6h16v12h-6M4 12a6 6 0 0 1 6 6M4 15a3 3 0 0 1 3 3M4 18v.01',
  Icons.gif_box_rounded: 'M4 5h16v14H4zM10 10H7v4h3v-2M13 10v4M19 10h-3v4M16 12h2',
  Icons.movie_filter_rounded: 'M4 8h16v11H4zM4 8l2-4M9 8l2-4M14 8l2-4M19 8l1-2',
  Icons.video_library_rounded: 'M8 4h12v11H8zM12.5 7l4 2.5-4 2.5zM16 19H4V8',
  Icons.movie_edit: 'M20 10V6H4v12h7M10 9l4 2.5-4 2.5zM14 20l1-3 5-5 2 2-5 5z',
  Icons.auto_fix_high_rounded: _wand,
  Icons.auto_awesome_rounded: 'M10 5l1.8 5.2L17 12l-5.2 1.8L10 19l-1.8-5.2L3 12l5.2-1.8zM18 4v4M16 6h4',
  Icons.merge_type_rounded: 'M12 20v-7L6 6M12 13l6-7M6 10V6h4M14 6h4v4',
  Icons.settings_rounded: 'M4 7h9M17 7h3M15 5v4M4 12h3M11 12h9M9 10v4M4 17h9M17 17h3M15 15v4',
  Icons.star_rounded: 'M12 4l2.5 5 5.5.8-4 3.9.9 5.5-4.9-2.6-4.9 2.6.9-5.5-4-3.9 5.5-.8z',
  Icons.lan_rounded: 'M9 4h6v5H9zM4 15h6v5H4zM14 15h6v5h-6zM12 9v3M7 15v-3h10v3',
  // Players e editor de vídeo (tocar e pausar ficam cheios, como em todo player)
  Icons.volume_up_rounded: 'M4 10v4h3l5 4V6l-5 4zM15.5 9a4.2 4.2 0 0 1 0 6M18 6.5a7.8 7.8 0 0 1 0 11',
  Icons.volume_off_rounded: 'M4 10v4h3l5 4V6l-5 4zM16 10l4 4M20 10l-4 4',
  Icons.replay_rounded: 'M8 5.66a7.5 7.5 0 1 1-3.4 4.9M9 2.6L8 5.66l3.1.5',
  Icons.replay_5_rounded:
      'M8 5.66a7.5 7.5 0 1 1-3.4 4.9M9 2.6L8 5.66l3.1.5M13.6 10h-3v2.1h1.5a1.45 1.45 0 0 1 0 2.9h-1.6',
  Icons.replay_10_rounded: 'M8 5.66a7.5 7.5 0 1 1-3.4 4.9M9 2.6L8 5.66l3.1.5M9.2 10.8l1-.8v5M14 10a1.3 1.3 0 0 0-1.3 1.3v2.4a1.3 1.3 0 0 0 2.6 0v-2.4a1.3 1.3 0 0 0-1.3-1.3',
  Icons.replay_30_rounded: 'M8 5.66a7.5 7.5 0 1 1-3.4 4.9M9 2.6L8 5.66l3.1.5M8.5 10h2.4l-1.3 1.9a1.55 1.55 0 1 1-1.3 2.3M14.6 10a1.3 1.3 0 0 0-1.3 1.3v2.4a1.3 1.3 0 0 0 2.6 0v-2.4a1.3 1.3 0 0 0-1.3-1.3',
  Icons.forward_5_rounded:
      'M16 5.66a7.5 7.5 0 1 0 3.4 4.9M15 2.6l1 3.06-3.1.5M13.6 10h-3v2.1h1.5a1.45 1.45 0 0 1 0 2.9h-1.6',
  Icons.forward_10_rounded: 'M16 5.66a7.5 7.5 0 1 0 3.4 4.9M15 2.6l1 3.06-3.1.5M9.2 10.8l1-.8v5M14 10a1.3 1.3 0 0 0-1.3 1.3v2.4a1.3 1.3 0 0 0 2.6 0v-2.4a1.3 1.3 0 0 0-1.3-1.3',
  Icons.forward_30_rounded: 'M16 5.66a7.5 7.5 0 1 0 3.4 4.9M15 2.6l1 3.06-3.1.5M8.5 10h2.4l-1.3 1.9a1.55 1.55 0 1 1-1.3 2.3M14.6 10a1.3 1.3 0 0 0-1.3 1.3v2.4a1.3 1.3 0 0 0 2.6 0v-2.4a1.3 1.3 0 0 0-1.3-1.3',
  Icons.lyrics_outlined: 'M4 6h12M4 11h7M4 16h5M17 17V9l3 1M17 17a2 2 0 1 1-2-2h2',
  Icons.lyrics_rounded: 'M4 6h12M4 11h7M4 16h5M17 17V9l3 1M17 17a2 2 0 1 1-2-2h2',
  Icons.shuffle_rounded: 'M4 7h3l9 10h4M4 17h3l3-3.3M13 10.3L16 7h4M18 5l2 2-2 2M18 15l2 2-2 2',
  Icons.skip_previous_rounded: 'M18 6v12l-9-6zM6 6v12',
  Icons.skip_next_rounded: 'M6 6v12l9-6zM18 6v12',
  Icons.repeat_rounded: 'M5 11V9a2 2 0 0 1 2-2h11M16 5l2 2-2 2M19 13v2a2 2 0 0 1-2 2H6M8 15l-2 2 2 2',
  Icons.repeat_one_rounded:
      'M5 11V9a2 2 0 0 1 2-2h11M16 5l2 2-2 2M19 13v2a2 2 0 0 1-2 2H6M8 15l-2 2 2 2M11.3 10.8l1-.8v4',
  Icons.equalizer_rounded: 'M6 19v-6M12 19V5M18 19v-9',
  Icons.timer_off_rounded: 'M12 5a8 8 0 1 0 0 16a8 8 0 1 0 0-16M10 2h4M4 4l16 17',
  Icons.fit_screen_rounded: 'M4 8V5h4M16 5h4v3M20 16v3h-4M8 19H4v-3M8 9h8v6H8z',
  Icons.crop_16_9_rounded: 'M3 7h18v10H3z',
  Icons.crop_landscape_rounded: 'M4 6h16v12H4z',
  Icons.panorama_wide_angle_rounded: 'M4 6c5 1.5 11 1.5 16 0v12c-5-1.5-11-1.5-16 0z',
  Icons.crop_square_rounded: 'M5 5h14v14H5z',
  Icons.closed_caption_rounded: 'M3 5h18v14H3zM10.5 10.5a2 2 0 1 0 0 3M17 10.5a2 2 0 1 0 0 3',
  Icons.closed_caption_off_rounded: 'M3 5h18v14H3zM10.5 10.5a2 2 0 1 0 0 3M17 10.5a2 2 0 1 0 0 3M4 3l16 18',
  Icons.picture_in_picture_alt_rounded: 'M3 5h18v14H3zM12 12h6v4h-6z',
  Icons.graphic_eq_rounded: 'M4 10v4M8 6v12M12 9v6M16 4v16M20 10v4',
  Icons.bedtime_rounded: 'M19 14.5a7.5 7.5 0 1 1-9-9.5a7 7 0 0 0 9 9.5z',
};

@visibleForTesting
Map<IconData, String> get lineIconPaths => _paths;

/// [icon] em traço de 1,8 (na grade de 24), ou o ícone do Material quando não há desenho.
class LineIcon extends StatelessWidget {
  const LineIcon(this.icon, {super.key, this.size, this.color, this.stroke = 1.8, this.semanticLabel});
  final IconData icon;
  final double? size; // null: o tamanho pedido por quem está em volta (botão, chip), ou 24
  final Color? color;
  final double stroke;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final ink = color ?? IconTheme.of(context).color ?? Theme.of(context).colorScheme.onSurface;
    final data = _paths[icon];
    final side = size ?? IconTheme.of(context).size ?? 24;
    if (data == null) return Icon(icon, size: side, color: ink, semanticLabel: semanticLabel);
    // Como o Icon do Flutter: num espaço maior (campo, botão, círculo) o desenho fica no centro, sem esticar.
    final paint = SizedBox.square(
      dimension: side,
      child: Center(
        child: CustomPaint(size: Size.square(side), painter: _LinePainter(data, ink, stroke)),
      ),
    );
    return semanticLabel == null ? paint : Semantics(label: semanticLabel, child: paint);
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.data, this.color, this.stroke);
  final String data;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
      svgPath(data),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.data != data || old.color != color || old.stroke != stroke;
}

final _cache = <String, Path>{};
final _tokens = RegExp(r'([a-zA-Z])|(-?(?:\d+\.\d+|\.\d+|\d+))');

/// `d` de um SVG como [Path]: M, L, H, V, C, S, A e Z, absolutos ou relativos. Só para desenhos do próprio app.
Path svgPath(String d) => _cache[d] ??= _parse(d);

Path _parse(String d) {
  final path = Path();
  final tokens = [for (final m in _tokens.allMatches(d)) m[0]!];
  var i = 0;
  var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
  var ctrlX = 0.0, ctrlY = 0.0; // 2º ponto de controle da última curva, espelhado pelo S
  var cmd = '';
  double next() => double.parse(tokens[i++]);
  while (i < tokens.length) {
    if (RegExp('[a-zA-Z]').hasMatch(tokens[i])) cmd = tokens[i++];
    final rel = cmd == cmd.toLowerCase();
    final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
    final op = cmd.toUpperCase();
    switch (op) {
      case 'M':
        x = ox + next();
        y = oy + next();
        path.moveTo(x, y);
        startX = x;
        startY = y;
        cmd = rel ? 'l' : 'L'; // pares seguintes são linhas
      case 'L':
        x = ox + next();
        y = oy + next();
        path.lineTo(x, y);
      case 'H':
        x = ox + next();
        path.lineTo(x, y);
      case 'V':
        y = oy + next();
        path.lineTo(x, y);
      case 'C' || 'S':
        final x1 = op == 'C' ? ox + next() : 2 * x - ctrlX;
        final y1 = op == 'C' ? oy + next() : 2 * y - ctrlY;
        ctrlX = ox + next();
        ctrlY = oy + next();
        x = ox + next();
        y = oy + next();
        path.cubicTo(x1, y1, ctrlX, ctrlY, x, y);
      case 'A':
        final radius = Radius.elliptical(next(), next());
        final rotation = next();
        final large = next() != 0, clockwise = next() != 0;
        x = ox + next();
        y = oy + next();
        path.arcToPoint(Offset(x, y), radius: radius, rotation: rotation, largeArc: large, clockwise: clockwise);
      case 'Z':
        path.close();
        x = startX;
        y = startY;
      default:
        throw FormatException('Comando de SVG não suportado: $cmd', d);
    }
    if (op != 'C' && op != 'S') {
      ctrlX = x;
      ctrlY = y;
    }
  }
  return path;
}
