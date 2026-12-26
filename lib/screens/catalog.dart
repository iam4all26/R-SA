import 'package:flutter/material.dart';

class SaItem {
  final String title;
  final String sub;
  final IconData icon;
  const SaItem(this.title, this.sub, this.icon);
}

/// Every page from the mockups, grouped as on the More screen.
const Map<String, List<SaItem>> saGroups = {
  'Schools & Plans': [
    SaItem('Create School', 'Manually provision a new school', Icons.add_business_outlined),
    SaItem('Subscription Plans', 'Manage platform plans and pricing', Icons.layers_outlined),
    SaItem('Trial Codes', 'Generate and manage trial access', Icons.confirmation_number_outlined),
  ],
  'SMS': [
    SaItem('SMS Reseller Store', 'Wallet, units and pricing tiers', Icons.storefront_outlined),
    SaItem('SMS History', 'Message logs and sending records', Icons.history),
    SaItem('Broadcast System', 'Send SMS to multiple schools', Icons.send_outlined),
    SaItem('Message Schools', 'Send a notice to school admins (website and app)', Icons.campaign_outlined),
    SaItem('SMS Gateway', 'API settings for sending SMS', Icons.sms_outlined),
  ],
  'Training & Content': [
    SaItem('Recordly Academy', 'Training videos and tutorials', Icons.smart_display_outlined),
    SaItem('Global Scheme Library', 'Curriculum and scheme of work', Icons.menu_book_outlined),
  ],
  'Team & Security': [
    SaItem('Staff Accounts', 'Customer support and other team roles', Icons.support_agent_outlined),
    SaItem('Activity Log', 'Who did what, when, where, why and how', Icons.fact_check_outlined),
  ],
  'System Control': [
    SaItem('Global Menu Editor', 'Manage system menu for schools', Icons.list_alt_outlined),
    SaItem('Gender Dictionary', 'Standard gender terms and mapping', Icons.groups_outlined),
    SaItem('AI Configuration', 'Platform AI settings', Icons.auto_awesome_outlined),
    SaItem('Global Settings', 'Platform configuration and integrations', Icons.settings_outlined),
    SaItem('SMTP Configuration', 'Email server for notifications', Icons.mail_outline),
    SaItem('System Backups', 'Create and manage platform backups', Icons.backup_outlined),
    SaItem('SQL Migration', 'Run SQL across all schools', Icons.storage_outlined),
    SaItem('School Health Scan', 'Check every school for structure problems', Icons.health_and_safety_outlined),
    SaItem('Arabic / UTF-8', 'Let a school save Arabic and other scripts', Icons.translate),
    SaItem('Error Log', 'Read errors by school, then clear the log', Icons.bug_report_outlined),
    SaItem('School Tools', 'Repair tools for one school at a time', Icons.build_outlined),
    SaItem('Smart Schema Sync', 'Add missing tables and columns to schools', Icons.sync_alt),
    SaItem('Global Registry Backfill', 'Refresh the global school list from each school', Icons.account_tree_outlined),
    SaItem('Passport Migration', 'Move loose passports into school folders', Icons.photo_library_outlined),
    SaItem('Referral Management', 'Referral programme and rewards', Icons.card_giftcard_outlined),
    SaItem('App Versions', 'Control app updates for all schools', Icons.system_update_outlined),
  ],
};
