from html.parser import HTMLParser
import json
from pathlib import Path
import re
import unittest


ROOT = Path(__file__).resolve().parents[1]


class LocalReferences(HTMLParser):
    def __init__(self):
        super().__init__()
        self.references = []
        self.ids = set()

    def handle_starttag(self, tag, attrs):
        attributes = dict(attrs)
        if attributes.get("id"):
            self.ids.add(attributes["id"])
        for name in ("href", "src", "data-draft", "data-release-manifest"):
            if attributes.get(name):
                self.references.append(attributes[name])


class SitePrelaunchTests(unittest.TestCase):
    def test_all_pages_have_local_assets_and_documents(self):
        pages = list(ROOT.rglob("*.html"))
        self.assertGreaterEqual(len(pages), 6)
        for page in pages:
            parser = LocalReferences()
            parser.feed(page.read_text(encoding="utf-8"))
            for reference in parser.references:
                if reference.startswith(("https://", "http://", "mailto:", "tel:")):
                    continue
                path, separator, fragment = reference.partition("#")
                target = (ROOT / path.lstrip("/")) if path.startswith("/") else (page.parent / path)
                if not path:
                    target = page
                target = target.resolve()
                if target.is_dir():
                    target = target / "index.html"
                self.assertTrue(target.is_file(), f"{page.relative_to(ROOT)} -> {reference}")
                if separator:
                    target_parser = LocalReferences()
                    target_parser.feed(target.read_text(encoding="utf-8"))
                    self.assertIn(fragment, target_parser.ids, f"Broken fragment: {page.relative_to(ROOT)} -> {reference}")

    def test_download_portal_uses_release_manifest_without_hosting_binaries(self):
        downloads = (ROOT / "telechargements.html").read_text(encoding="utf-8")
        manifest = json.loads((ROOT / "downloads.json").read_text(encoding="utf-8"))
        self.assertIn('data-release-manifest="downloads.json"', downloads)
        self.assertIn("La version Android de CIME est disponible", downloads)
        self.assertIn("Windows n’est pas encore téléchargeable.", downloads)
        self.assertNotIn("preview-banner", downloads)
        self.assertNotIn("STAGING", downloads)
        self.assertNotIn("pilote", downloads.lower())
        self.assertNotIn("outputs/", downloads)
        self.assertNotIn("APK Debug", downloads)
        self.assertEqual(manifest["channel"], "current")
        self.assertEqual({item["platform"] for item in manifest["downloads"]}, {"android", "windows"})
        android = next(item for item in manifest["downloads"] if item["platform"] == "android")
        windows = next(item for item in manifest["downloads"] if item["platform"] == "windows")
        self.assertEqual(android["status"], "published")
        self.assertEqual(android["version"], "0.1.0+3")
        self.assertEqual(android["sizeBytes"], 75118115)
        self.assertEqual(android["sha256"], "F91D12C4D9149ABDFF0AA587FDF2EE25823F312F7D260F3A20017E6FA3C87C79")
        self.assertEqual(android["signature"]["status"], "verified")
        self.assertEqual(windows["status"], "unavailable")
        self.assertIsNone(windows["url"])
        self.assertTrue((ROOT / "notes-android-0.1.0-build3.html").is_file())
        self.assertTrue((ROOT / "releases" / android["fileName"]).is_file())
        release_notes = (ROOT / "notes-android-0.1.0-build3.html").read_text(encoding="utf-8")
        self.assertNotIn("STAGING", release_notes)
        self.assertNotIn("pilote", release_notes.lower())
        self.assertIn("noindex,nofollow", downloads)

    def test_site_brand_is_the_product_and_not_a_company(self):
        homepage = (ROOT / "index.html").read_text(encoding="utf-8")
        config = json.loads((ROOT / "site-config.json").read_text(encoding="utf-8"))
        self.assertEqual(config["brandName"], "CIME")
        self.assertEqual(config["tagline"], "Gestion simple de votre activité")
        self.assertEqual(config["publisherName"], "Emmanuel Bénaja Yempabou TINDANO")
        self.assertEqual(config["publisherCapacity"], "Personne physique")
        self.assertIn("Gestion simple de votre activité", homepage)
        self.assertNotIn("GLUCK SIDE", homepage)
        scripts = (ROOT / "site.js").read_text(encoding="utf-8")
        self.assertIn("site-config.json", scripts)
        self.assertIn("publisherName", scripts)
        download_validator = (ROOT / "downloads.js").read_text(encoding="utf-8")
        self.assertIn("signature.status !== 'verified'", download_validator)
        self.assertIn("url.protocol !== 'https:'", download_validator)

    def test_public_contact_channels_are_present_and_actionable(self):
        config = json.loads((ROOT / "site-config.json").read_text(encoding="utf-8"))
        assistance = (ROOT / "assistance.html").read_text(encoding="utf-8")
        faq = (ROOT / "faq.html").read_text(encoding="utf-8")
        self.assertEqual(config["supportWhatsApp"], "+22653518565")
        self.assertEqual(config["supportPhone"], "+226 07 23 05 15")
        self.assertEqual(config["supportEmail"], "emmanuelbenajayempaboutindano@gmail.com")
        self.assertIn('href="https://wa.me/22653518565"', assistance)
        self.assertIn('href="tel:+22607230515"', assistance)
        self.assertIn('href="mailto:emmanuelbenajayempaboutindano@gmail.com"', assistance)
        self.assertIn("WhatsApp, téléphone ou e-mail", faq)

    def test_download_scripts_are_namespaced(self):
        site_downloads = (ROOT / "downloads.js").read_text(encoding="utf-8")
        site_script = (ROOT / "site.js").read_text(encoding="utf-8")
        self.assertIn("root.CimeDownloads", site_downloads)
        self.assertIn("window.CimeDownloads", site_script)

    def test_public_crawling_is_configured_without_indexing_unready_pages(self):
        downloads = (ROOT / "telechargements.html").read_text(encoding="utf-8")
        homepage = (ROOT / "index.html").read_text(encoding="utf-8")
        faq = (ROOT / "faq.html").read_text(encoding="utf-8")
        assistance = (ROOT / "assistance.html").read_text(encoding="utf-8")
        robots = (ROOT / "robots.txt").read_text(encoding="utf-8")
        sitemap = (ROOT / "sitemap.xml").read_text(encoding="utf-8")
        self.assertIn("noindex,nofollow", downloads)
        self.assertIn('content="index,follow"', homepage)
        self.assertIn('content="index,follow"', faq)
        self.assertIn('content="index,follow"', assistance)
        self.assertIn("Allow: /", robots)
        self.assertNotIn("Disallow: /legal/", robots)
        self.assertNotIn("Disallow: /telechargements.html", robots)
        self.assertIn("Sitemap: https://cime-vitrine.onrender.com/sitemap.xml", robots)
        self.assertIn("https://cime-vitrine.onrender.com/faq.html", sitemap)
        self.assertIn("https://cime-vitrine.onrender.com/assistance.html", sitemap)
        self.assertNotIn("/legal/", sitemap)
        self.assertNotIn("telechargements.html", sitemap)

    def test_public_pages_use_current_product_copy(self):
        faq = (ROOT / "faq.html").read_text(encoding="utf-8")
        homepage = (ROOT / "index.html").read_text(encoding="utf-8")
        self.assertIn('href="faq.html"', homepage)
        self.assertIn('content="index,follow"', faq)
        for page in (homepage, faq):
            lowered = page.lower()
            self.assertNotIn("phase de test", lowered)
            self.assertNotIn("préversion", lowered)
            self.assertNotIn("en cours de vérification", lowered)
            self.assertNotIn("version de démonstration", lowered)
        self.assertIn("Android est disponible", faq)
        self.assertIn("Windows n’est pas encore téléchargeable.", faq)

    def test_public_pages_have_search_and_social_metadata(self):
        for relative in ("index.html", "faq.html", "assistance.html"):
            page = (ROOT / relative).read_text(encoding="utf-8")
            self.assertRegex(page, r"<title>[^<]+</title>")
            self.assertIn('name="description"', page)
            self.assertIn('rel="canonical"', page)
            self.assertIn('property="og:title"', page)
            self.assertIn('property="og:description"', page)
            self.assertIn('property="og:image"', page)
            self.assertIn('name="twitter:card" content="summary_large_image"', page)
            self.assertIn("assets/favicon.ico", page)
        self.assertTrue((ROOT / "assets" / "cime-social-preview.jpg").is_file())
        self.assertTrue((ROOT / "assets" / "favicon.ico").is_file())

    def test_images_have_alt_attributes_and_404_is_custom(self):
        for page in ROOT.rglob("*.html"):
            text = page.read_text(encoding="utf-8")
            for image in re.findall(r"<img\b[^>]*>", text, flags=re.IGNORECASE):
                self.assertRegex(image, r"\balt\s*=", f"Missing alt: {page.relative_to(ROOT)}")
        not_found = (ROOT / "404.html").read_text(encoding="utf-8")
        self.assertIn("Cette page s’est égarée", not_found)
        self.assertIn('content="noindex,follow"', not_found)

    def test_optional_analytics_waits_for_consent_and_has_no_frontend_secrets(self):
        config = json.loads((ROOT / "site-config.json").read_text(encoding="utf-8"))
        script = (ROOT / "site.js").read_text(encoding="utf-8")
        self.assertEqual(config["analyticsMeasurementId"], "")
        self.assertIn("saveConsent('accepted')", script)
        self.assertIn("saveConsent('rejected')", script)
        self.assertIn("loadAnalytics(measurementId)", script)
        self.assertIn("navigator.globalPrivacyControl", script)
        self.assertNotIn("SUPABASE_SERVICE_ROLE_KEY", script)
        self.assertNotIn("TWILIO_AUTH_TOKEN", script)
        self.assertNotIn("PAYDUNYA_MASTER_KEY", script)

    def test_text_and_focus_accent_colors_meet_contrast_targets(self):
        styles = (ROOT / "styles.css").read_text(encoding="utf-8")
        lime = re.search(r"--lime:(#[0-9a-fA-F]{6})", styles).group(1)
        orange = re.search(r"--orange:(#[0-9a-fA-F]{6})", styles).group(1)

        def luminance(color):
            channels = [int(color[index:index + 2], 16) / 255 for index in (1, 3, 5)]
            channels = [value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4 for value in channels]
            return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]

        def contrast(first, second):
            high, low = sorted((luminance(first), luminance(second)), reverse=True)
            return (high + 0.05) / (low + 0.05)

        self.assertGreaterEqual(contrast(lime, "#ffffff"), 4.5)
        self.assertGreaterEqual(contrast(orange, "#ffffff"), 3.0)

    def test_legal_pages_keep_legal_warning_without_draft_labels(self):
        for relative in ("legal/conditions.html", "legal/confidentialite.html",
                         "legal/mentions.html"):
            page = (ROOT / relative).read_text(encoding="utf-8").lower()
            self.assertNotIn("brouillon", page)
            self.assertNotIn("ne pas publier", page)
            self.assertIn("noindex,nofollow", page)
        for relative in ("legal/CONDITIONS_UTILISATION_DRAFT.md",
                         "legal/POLITIQUE_CONFIDENTIALITE_DRAFT.md"):
            page = (ROOT / relative).read_text(encoding="utf-8").lower()
            self.assertNotIn("brouillon", page)
            self.assertNotIn("ne pas publier", page)

    def test_mobile_navigation_and_security_headers_are_prepared(self):
        styles = (ROOT / "styles.css").read_text(encoding="utf-8")
        headers = (ROOT / "_headers").read_text(encoding="utf-8")
        self.assertIn("@media(max-width:640px)", styles)
        self.assertIn("Content-Security-Policy", headers)
        self.assertIn("frame-ancestors 'none'", headers)


if __name__ == "__main__":
    unittest.main()
