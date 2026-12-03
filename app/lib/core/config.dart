/// Same Supabase project as the web site (src/4b-cloud.js). The publishable key is
/// meant to ship in clients: Row Level Security and the Postgres functions decide
/// what each signed-in user may read or change.
class AppConfig {
  static const supabaseUrl = 'https://soysfbirinxmkivenvnp.supabase.co';
  static const supabaseKey = 'sb_publishable_s8gZKounghBOLKBAFgxe0g_EP-aQ6f7';

  /// The web site. Ticket QR codes open its verify page, and password-reset
  /// e-mails link back to it (the reset form lives there).
  static const webUrl = 'https://romany0093-prog.github.io/Rehlaty/';

  static const supportEmail = 'support@travelu.eg';
  static const maxOpenRequests = 3;
}
