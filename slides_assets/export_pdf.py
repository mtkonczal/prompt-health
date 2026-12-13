"""Export healthcare_model_slides.html to healthcare_model_slides.pdf via Playwright.

Run from cracking_HISIM2 root: python3 slides_assets/export_pdf.py
"""
from pathlib import Path
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parent.parent
HTML = ROOT / "healthcare_model_slides.html"
OUT = ROOT / "healthcare_model_slides.pdf"

with sync_playwright() as p:
    browser = p.chromium.launch(channel="chrome")
    page = browser.new_page(viewport={"width": 1280, "height": 720})
    page.goto(f"{HTML.as_uri()}?print-pdf", wait_until="networkidle")
    page.evaluate("() => document.fonts.ready")
    page.wait_for_timeout(400)
    page.pdf(
        path=str(OUT),
        width="1280px",
        height="720px",
        print_background=True,
        margin={"top": "0", "right": "0", "bottom": "0", "left": "0"},
    )
    browser.close()

print(f"Wrote {OUT.name}")
