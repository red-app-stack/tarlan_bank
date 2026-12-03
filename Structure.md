# Project structure

This tree describes the current `tarlan_bank` repository. It lists project
sources and assets only; build output, IDE metadata, caches and generated
platform tooling directories are omitted. Empty directories are kept.

```
tarlan_bank/
├── README.md
├── Structure.md
├── analysis_options.yaml
├── firebase.json
├── firestore.indexes.json
├── firestore.rules
├── l10n.yaml
├── pubspec.yaml
├── test/
├── .md
│   ├── CHANGES.md
│   ├── FUTURE_CHECKLIST.md
│   ├── ICON_SYSTEM.md
│   ├── MIGRATION_PLAN.md
│   ├── NEW_SCREEN_REQUIREMENTS.md
│   ├── PROFILE_PICTURES.md
│   ├── investments_screen_plan_ru.md
│   └── notice_if_we_use_third-party.md
├── assets
│   ├── fonts
│   │   ├── Inter-Bold.ttf
│   │   ├── Inter-BoldItalic.ttf
│   │   ├── Inter-Italic.ttf
│   │   ├── Inter-OFL.txt
│   │   ├── Inter-Regular.ttf
│   │   └── Inter-SemiBold.ttf
│   ├── icons
│   │   ├── icon.svg
│   │   ├── action
│   │   │   └── .gitkeep
│   │   ├── brand
│   │   │   └── .gitkeep
│   │   ├── button
│   │   │   ├── add.svg
│   │   │   ├── edit.svg
│   │   │   ├── history.svg
│   │   │   └── select_account.svg
│   │   ├── chat
│   │   │   └── .gitkeep
│   │   ├── scan
│   │   │   ├── flashlight.svg
│   │   │   ├── flashlight_on.svg
│   │   │   └── gallery.svg
│   │   ├── shell
│   │   │   ├── .gitkeep
│   │   │   ├── avatar_empty.svg
│   │   │   ├── home.svg
│   │   │   ├── home_active.svg
│   │   │   ├── menu.svg
│   │   │   ├── menu_active.svg
│   │   │   ├── notifications.svg
│   │   │   ├── qr.svg
│   │   │   ├── qr_active.svg
│   │   │   ├── search.svg
│   │   │   └── search_active.svg
│   │   └── widget
│   │       ├── .gitkeep
│   │       ├── ai_agent.svg
│   │       ├── credits.svg
│   │       ├── deposits.svg
│   │       ├── investments.svg
│   │       ├── payments.svg
│   │       └── transfers.svg
│   └── images
│       ├── accent_image_1.png
│       ├── accent_image_2.png
│       ├── accent_image_3.png
│       ├── accent_image_4.png
│       ├── amazon.png
│       ├── app_icon.png
│       ├── credit.png
│       ├── creditcard.png
│       ├── deposit.png
│       ├── google.png
│       ├── installment.png
│       ├── internet.png
│       ├── investments.png
│       ├── phone.png
│       ├── pinterest.png
│       ├── transport.png
│       └── utilities.png
└── lib
    ├── controllers/
    ├── debug/
    ├── firebase_options.dart
    ├── main.dart
    ├── providers/
    ├── routes/
    ├── app
    │   ├── app.dart
    │   ├── providers
    │   │   ├── app_services.dart
    │   │   └── service_providers.dart
    │   ├── router
    │   │   ├── app_router.dart
    │   │   └── auth_navigation.dart
    │   └── shell
    │       ├── main_shell.dart
    │       └── shell_top_bar.dart
    ├── core
    │   ├── config
    │   │   └── service_urls.dart
    │   ├── errors
    │   │   ├── app_failure.dart
    │   │   └── firebase_error_mapping.dart
    │   ├── firebase
    │   │   └── firestore_db.dart
    │   ├── locale
    │   │   └── app_locale.dart
    │   ├── logging
    │   │   └── app_logger.dart
    │   ├── network
    │   │   ├── dio_manager.dart
    │   │   ├── interceptors.dart
    │   │   ├── server_service.dart
    │   │   └── service_url_resolver.dart
    │   ├── platform
    │   │   └── screen_protect_service.dart
    │   ├── router
    │   │   ├── app_navigation.dart
    │   │   ├── auth_intent.dart
    │   │   ├── routes.dart
    │   │   ├── shell_index_provider.dart
    │   │   └── system_back.dart
    │   ├── storage
    │   │   ├── key_value_store.dart
    │   │   ├── secure_store.dart
    │   │   └── user_settings.dart
    │   ├── theme
    │   │   ├── app_colors.dart
    │   │   ├── app_colors_dark.dart
    │   │   ├── app_colors_light.dart
    │   │   ├── app_theme.dart
    │   │   ├── glass_settings.dart
    │   │   ├── theme_extension.dart
    │   │   └── theme_settings.dart
    │   ├── utils
    │   │   ├── formatters.dart
    │   │   ├── phone_launcher.dart
    │   │   └── phone_number.dart
    │   └── widgets
    │       ├── amount_input.dart
    │       ├── app_icons.dart
    │       ├── app_snack_bar.dart
    │       ├── cached_user_avatar.dart
    │       ├── custom_card.dart
    │       ├── custom_input_field.dart
    │       ├── exit_app_dialog.dart
    │       ├── frosted_app_bar.dart
    │       ├── glass_page_app_bar.dart
    │       ├── glass_pill_button.dart
    │       ├── glass_widget_grid.dart
    │       ├── liquid_motion.dart
    │       ├── list_item.dart
    │       ├── menu_models.dart
    │       ├── mesh_background.dart
    │       ├── overlay_helper.dart
    │       ├── placeholder_screen.dart
    │       ├── screen_padding.dart
    │       ├── section_header.dart
    │       └── service_item.dart
    ├── features
    │   ├── accounts
    │   │   ├── data
    │   │   │   └── firestore_accounts_repository.dart
    │   │   ├── domain
    │   │   │   ├── account_model.dart
    │   │   │   ├── accounts_repository.dart
    │   │   │   ├── card_model.dart
    │   │   │   ├── product_type.dart
    │   │   │   └── recipient_lookup.dart
    │   │   ├── presentation
    │   │   │   ├── product_labels.dart
    │   │   │   ├── screens
    │   │   │   │   ├── card_details_screen.dart
    │   │   │   │   └── create_account_screen.dart
    │   │   │   └── widgets
    │   │   │       ├── account_card.dart
    │   │   │       ├── accounts_strip.dart
    │   │   │       ├── debit_balance.dart
    │   │   │       └── open_account_dialog.dart
    │   │   └── providers
    │   │       ├── accounts_providers.dart
    │   │       └── selected_card.dart
    │   ├── auth
    │   │   ├── data
    │   │   │   ├── account_deletion_repository.dart
    │   │   │   ├── auth_state_service.dart
    │   │   │   ├── email_verification_cooldown_store.dart
    │   │   │   ├── firebase_auth_repository.dart
    │   │   │   ├── profile_picture_service.dart
    │   │   │   ├── user_repository.dart
    │   │   │   └── verification_service.dart
    │   │   ├── domain
    │   │   │   ├── access_policy.dart
    │   │   │   ├── account_deletion_plan.dart
    │   │   │   ├── auth_repository.dart
    │   │   │   ├── auth_user.dart
    │   │   │   ├── email_verification_throttle.dart
    │   │   │   ├── password_validation.dart
    │   │   │   ├── profile_completeness.dart
    │   │   │   ├── reauth_method.dart
    │   │   │   ├── user_model.dart
    │   │   │   └── user_profile.dart
    │   │   ├── presentation
    │   │   │   ├── password_rule_labels.dart
    │   │   │   ├── screens
    │   │   │   │   ├── complete_profile_screen.dart
    │   │   │   │   ├── login_screen.dart
    │   │   │   │   ├── reauth_screen.dart
    │   │   │   │   └── verification_link_screen.dart
    │   │   │   └── widgets
    │   │   │       ├── auth_text_field.dart
    │   │   │       ├── email_verification_dialog.dart
    │   │   │       ├── profile_picture_avatar.dart
    │   │   │       └── verification_dialog.dart
    │   │   └── providers
    │   │       ├── account_deletion.dart
    │   │       ├── auth_providers.dart
    │   │       ├── email_link_provider.dart
    │   │       ├── profile_picture_provider.dart
    │   │       └── reauth_provider.dart
    │   ├── chat
    │   │   ├── data
    │   │   │   └── chat_service.dart
    │   │   ├── domain
    │   │   │   ├── ai_chat_repository.dart
    │   │   │   └── message.dart
    │   │   └── presentation
    │   │       ├── screens
    │   │       │   └── chatbot_screen.dart
    │   │       └── widgets
    │   │           ├── bot_rich_text.dart
    │   │           ├── chat_composer.dart
    │   │           ├── chat_icons.dart
    │   │           ├── chat_message_bubbles.dart
    │   │           ├── chat_message_view.dart
    │   │           └── message_options_sheet.dart
    │   ├── exchange
    │   │   ├── data
    │   │   │   ├── exchange_rate_cache.dart
    │   │   │   └── firestore_exchange_repository.dart
    │   │   ├── domain
    │   │   │   ├── exchange_rate.dart
    │   │   │   ├── exchange_rates_snapshot.dart
    │   │   │   └── exchange_repository.dart
    │   │   ├── presentation
    │   │   │   ├── rate_display.dart
    │   │   │   └── widgets
    │   │   │       └── currency_rates_card.dart
    │   │   └── providers
    │   │       └── exchange_providers.dart
    │   ├── home
    │   │   └── presentation
    │   │       └── screens
    │   │           └── home_screen.dart
    │   ├── investments
    │   │   ├── data
    │   │   │   ├── firestore_investments_repository.dart
    │   │   │   └── sample_investments.dart
    │   │   ├── domain
    │   │   │   ├── instrument.dart
    │   │   │   └── portfolio.dart
    │   │   ├── presentation
    │   │   │   ├── screens
    │   │   │   │   └── investments_screen.dart
    │   │   │   └── widgets
    │   │   │       ├── asset_sheet.dart
    │   │   │       ├── change_badge.dart
    │   │   │       ├── invest_format.dart
    │   │   │       ├── invest_ui.dart
    │   │   │       ├── investments_home_widget.dart
    │   │   │       └── price_chart.dart
    │   │   └── providers
    │   │       └── investments_providers.dart
    │   ├── menu
    │   │   └── presentation
    │   │       └── screens
    │   │           └── menu_screen.dart
    │   ├── notifications
    │   │   ├── data
    │   │   │   ├── background_handler.dart
    │   │   │   └── notification_service.dart
    │   │   ├── domain
    │   │   │   └── notification_deep_link.dart
    │   │   └── providers
    │   │       └── notification_providers.dart
    │   ├── payments
    │   │   └── presentation
    │   │       └── screens
    │   │           ├── payment_history_screen.dart
    │   │           └── payments_screen.dart
    │   ├── profile
    │   │   └── presentation
    │   │       └── screens
    │   │           └── profile_screen.dart
    │   ├── qr
    │   │   └── presentation
    │   │       ├── screens
    │   │       │   └── qr_screen.dart
    │   │       └── widgets
    │   │           ├── qr_mode_switch.dart
    │   │           ├── scanner_error_widget.dart
    │   │           └── scanner_overlay.dart
    │   ├── security
    │   │   ├── data
    │   │   │   ├── face_verification_repository.dart
    │   │   │   ├── face_verification_store.dart
    │   │   │   ├── pin_lockout_store.dart
    │   │   │   └── user_data_recovery.dart
    │   │   ├── domain
    │   │   │   ├── face_gate.dart
    │   │   │   ├── face_liveness.dart
    │   │   │   ├── inactivity_tracker.dart
    │   │   │   ├── pin_gate.dart
    │   │   │   └── pin_lockout.dart
    │   │   ├── presentation
    │   │   │   ├── screens
    │   │   │   │   ├── biometric_setup_screen.dart
    │   │   │   │   ├── code_entering_screen.dart
    │   │   │   │   ├── face_verification_screen.dart
    │   │   │   │   └── security_settings_screen.dart
    │   │   │   └── widgets
    │   │   │       ├── face_glass_panel.dart
    │   │   │       ├── face_tip.dart
    │   │   │       ├── inactivity_guard.dart
    │   │   │       ├── oval_guide_painter.dart
    │   │   │       ├── pin_code_indicators.dart
    │   │   │       ├── pin_keypad.dart
    │   │   │       └── pin_shake.dart
    │   │   └── providers
    │   │       ├── face_gate_provider.dart
    │   │       └── pin_gate_provider.dart
    │   └── transactions
    │       ├── data
    │       │   ├── firestore_transactions_repository.dart
    │       │   ├── server_recipient_repository.dart
    │       │   └── server_transactions_repository.dart
    │       ├── domain
    │       │   ├── recipient_lookup_guard.dart
    │       │   ├── transaction_model.dart
    │       │   ├── transactions_repository.dart
    │       │   └── transfer_validation.dart
    │       ├── presentation
    │       │   ├── screens
    │       │   │   ├── card_transfer_screen.dart
    │       │   │   ├── convert_screen.dart
    │       │   │   ├── phone_transfer_screen.dart
    │       │   │   ├── self_transfer_screen.dart
    │       │   │   ├── transaction_details_screen.dart
    │       │   │   ├── transfer_history_screen.dart
    │       │   │   └── transfers_screen.dart
    │       │   └── widgets
    │       │       ├── account_dropdown.dart
    │       │       ├── history_base.dart
    │       │       ├── lookup_identity_row.dart
    │       │       ├── masked_input_value.dart
    │       │       ├── recipient_identity.dart
    │       │       ├── transfer_action_bar.dart
    │       │       ├── transfer_amount_controller.dart
    │       │       ├── transfer_error_message.dart
    │       │       └── transfer_header.dart
    │       └── providers
    │           ├── favorite_transfers_provider.dart
    │           ├── transactions_providers.dart
    │           └── transfer_ui_providers.dart
    ├── l10n
    │   ├── app_localizations.dart
    │   ├── app_localizations_en.dart
    │   ├── app_localizations_kk.dart
    │   ├── app_localizations_ru.dart
    │   └── arb
    │       ├── app_en.arb
    │       ├── app_kk.arb
    │       └── app_ru.arb
    └── views
        └── chat/
```

