from html.parser import HTMLParser
import json
from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[1]


class LocalReferences(HTMLParser):
    def __init__(self):
        super().__init__()
        self.references = []

    def handle_starttag(self, tag, attrs):
        attributes = dict(attrs)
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
                if reference.startswith(("#", "https://", "http://", "mailto:", "tel:")):
                    continue
                target = (page.parent / reference.split("#", 1)[0]).resolve()
                if target.is_dir():
                    target = target / "index.html"
                self.assertTrue(target.is_file(), f"{page.relative_to(ROOT)} -> {reference}")

    def test_download_portal_uses_release_manifest_without_hosting_binaries(self):
        downloads = (ROOT / "telechargements.html").read_text(encoding="utf-8")
        manifest = json.loads((ROOT / "downloads.json").read_text(encoding="utf-8"))
        self.assertIn('data-release-manifest="downloads.json"', downloads)
        self.assertIn("Quand une version sera prête", downloads)
        self.assertIn("Aucun fichier d’installation n’est encore disponible", downloads)
        self.assertNotIn("outputs/", downloads)
        self.assertNotIn("APK Debug", downloads)
        self.assertEqual(manifest["channel"], "preparing")
        self.assertEqual({item["platform"] for item in manifest["downloads"]}, {"android", "windows"})
        self.assertTrue(all(item["status"] == "unavailable" for item in manifest["downloads"]))
        self.assertTrue(all(item["url"] is None and item["sha256"] is None for item in manifest["downloads"]))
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

    def test_app_and_admin_display_names_match_cime(self):
        repo = ROOT.parent
        admin_title = (repo / "gluck_one_admin" / "index.html").read_text(encoding="utf-8")
        admin_package_path = repo / "gluck_one_admin" / "package.json"
        admin_package = json.loads(admin_package_path.read_text(encoding="utf-8"))
        self.assertIn("<title>CIME ADMIN</title>", admin_title)
        self.assertEqual(admin_package["name"], "cime-admin")

        android_labels_path = (
            repo / "gluck_one_app" / "android" / "app" / "src" / "main"
            / "res" / "values" / "strings.xml"
        )
        android_labels = android_labels_path.read_text(encoding="utf-8")
        ios_plist = (repo / "gluck_one_app" / "ios" / "Runner" / "Info.plist").read_text(encoding="utf-8")
        windows_cmake = (repo / "gluck_one_app" / "windows" / "CMakeLists.txt").read_text(encoding="utf-8")
        windows_resources = (repo / "gluck_one_app" / "windows" / "runner" / "Runner.rc").read_text(encoding="utf-8")
        self.assertIn('<string name="app_name">CIME</string>', android_labels)
        self.assertRegex(ios_plist, r"<key>CFBundleDisplayName</key>\s*<string>CIME</string>")
        self.assertIn('set(BINARY_NAME "CIME")', windows_cmake)
        self.assertIn('VALUE "ProductName", "CIME"', windows_resources)

        site_downloads = (ROOT / "downloads.js").read_text(encoding="utf-8")
        site_script = (ROOT / "site.js").read_text(encoding="utf-8")
        self.assertIn("root.CimeDownloads", site_downloads)
        self.assertIn("window.CimeDownloads", site_script)

    def test_prelaunch_crawling_is_blocked(self):
        downloads = (ROOT / "telechargements.html").read_text(encoding="utf-8")
        robots = (ROOT / "robots.txt").read_text(encoding="utf-8")
        self.assertIn("noindex,nofollow", downloads)
        self.assertIn("Disallow: /", robots)

    def test_faq_is_linked_and_discloses_prelaunch_limits(self):
        faq = (ROOT / "faq.html").read_text(encoding="utf-8")
        homepage = (ROOT / "index.html").read_text(encoding="utf-8")
        self.assertIn('href="faq.html"', homepage)
        self.assertIn("noindex,nofollow", faq)
        self.assertIn("les paiements réels ne sont pas activés", faq.lower())
        self.assertIn("paiement de démonstration", faq.lower())
        self.assertIn("ne sont pas approuvées", faq)

    def test_legal_pages_are_explicitly_drafts(self):
        for relative in ("legal/conditions.html", "legal/confidentialite.html",
                         "legal/mentions.html"):
            page = (ROOT / relative).read_text(encoding="utf-8")
            self.assertIn("BROUILLON", page)
            self.assertIn("noindex,nofollow", page)

    def test_mobile_navigation_and_security_headers_are_prepared(self):
        styles = (ROOT / "styles.css").read_text(encoding="utf-8")
        headers = (ROOT / "_headers").read_text(encoding="utf-8")
        self.assertIn("@media(max-width:640px)", styles)
        self.assertIn("Content-Security-Policy", headers)
        self.assertIn("frame-ancestors 'none'", headers)


if __name__ == "__main__":
    unittest.main()
