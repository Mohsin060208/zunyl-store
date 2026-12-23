/* One config.js per storefront. Everything else (name, logo, banner, colors, footer, social links…) comes from the database. */
window.STORE_CONFIG = {
  SUPABASE_URL: "https://kzgkflwrksyrnxkxsvpk.supabase.co",        // Supabase → Project Settings → Integrations → Data API → API URL
  SUPABASE_ANON_KEY: "sb_publishable_P37_49iVT7cYNLxgz4V9SA_Qe4FwzID",   // Supabase → Project Settings → API Keys → API Key
  BRAND_SLUG: "zunyl",   // which brand this storefront shows (can be previewed with ?brand=slug)
  CURRENCY: "Rs.",
  // Fallback images, used until the brand has its own logo/banner uploaded in the admin app
  ASSETS: { logo: "assets/logo-circle.png", banner: "assets/banner.jpg", bannerMobile: "assets/logo.jpg" }
};
