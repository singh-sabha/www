"""Builds the fillable Anand Karaj booking form (priv/static/documents/anand_karaj_booking.pdf).

Run with Python 3.10+ and reportlab: python anand_karaj_booking.py OUTPUT.pdf
"""
import sys
from reportlab.lib.colors import HexColor, white
from reportlab.lib.pagesizes import letter
from reportlab.pdfgen import canvas

OUT = sys.argv[1]
W, H = letter
M = 54  # margin
INK = HexColor("#0a0a0a")
MUTED = HexColor("#525252")
FAINT = HexColor("#8a8a8a")
LINE = HexColor("#d4d4d4")
FILL = HexColor("#fafafa")
BOLD, REG = "Helvetica-Bold", "Helvetica"

c = canvas.Canvas(OUT, pagesize=letter)
c.setTitle("Anand Karaj Booking Form")
c.setAuthor("Gurdwara Singh Sabha")
c.setSubject("Anand Karaj booking form and guidelines")
form = c.acroForm


def flag(x, y, s):
    """The site's flag mark, from its 24x24 SVG path, top-left at (x, y)."""
    p = c.beginPath()
    pt = lambda px, py: (x + px * s, y - py * s)
    p.moveTo(*pt(18, 22))
    p.lineTo(*pt(18, 2.8))
    p.lineTo(*pt(5.45, 7.78))
    p.lineTo(*pt(5.45, 9.22))
    p.lineTo(*pt(18, 15.5))
    c.setFillColor(INK)
    c.setStrokeColor(INK)
    c.setLineWidth(2 * s)
    c.setLineJoin(1)
    c.drawPath(p, fill=1, stroke=1)


def header(page):
    flag(M - 4, H - 40, 1.0)
    c.setFillColor(INK)
    c.setFont(BOLD, 11)
    c.drawString(M + 20, H - 56, "Gurdwara Singh Sabha")
    c.setFont(REG, 8.5)
    c.setFillColor(MUTED)
    c.drawRightString(W - M, H - 50, "470 Cecelia Rd, Victoria, BC V8T 4T5")
    c.drawRightString(W - M, H - 61, "bookings@singhsabha.net · singhsabha.net")
    c.setStrokeColor(LINE)
    c.setLineWidth(0.75)
    c.line(M, H - 74, W - M, H - 74)
    footer(page)


def footer(page):
    c.setStrokeColor(LINE)
    c.setLineWidth(0.75)
    c.line(M, 46, W - M, 46)
    c.setFont(REG, 8)
    c.setFillColor(FAINT)
    c.drawString(M, 32, "Anand Karaj Booking Form")
    c.drawRightString(W - M, 32, f"Page {page} of 2")


def step(n, title, y):
    """A numbered section heading like the website's form steps."""
    c.setFillColor(INK)
    c.circle(M + 9, y + 4, 9, stroke=0, fill=1)
    c.setFillColor(white)
    c.setFont(BOLD, 9.5)
    c.drawCentredString(M + 9, y + 0.8, str(n))
    c.setFillColor(INK)
    c.setFont(BOLD, 12.5)
    c.drawString(M + 26, y, title)
    return y - 26


def field(name, label, x, y, w, h=22, multiline=False, tip=None):
    """A labelled, fillable box. (x, y) is the label's baseline."""
    c.setFont(REG, 8.5)
    c.setFillColor(MUTED)
    c.drawString(x, y, label)
    form.textfield(
        name=name,
        tooltip=tip or label,
        x=x,
        y=y - 6 - h,
        width=w,
        height=h,
        borderColor=LINE,
        fillColor=FILL,
        textColor=INK,
        borderWidth=0.75,
        fontName=REG,
        fontSize=0 if multiline else 10,
        fieldFlags="multiline" if multiline else "",
        borderStyle="solid",
    )
    return y - 6 - h - 18


def checkbox(name, label, x, y):
    form.checkbox(
        name=name,
        tooltip=label,
        x=x,
        y=y - 3,
        size=13,
        buttonStyle="check",
        borderColor=LINE,
        fillColor=FILL,
        textColor=INK,
        borderWidth=0.75,
    )
    c.setFont(REG, 10)
    c.setFillColor(INK)
    c.drawString(x + 20, y, label)


# ---------------------------------------------------------------- page 1
header(1)
y = H - 116
c.setFillColor(INK)
c.setFont(BOLD, 24)
c.drawString(M, y, "Anand Karaj Booking Form")
y -= 20
c.setFont(REG, 10)
c.setFillColor(MUTED)
for line in [
    "Fill in this form and read the guidelines on page 2. Then upload it with copies of the",
    "bride's and groom's ID from your booking page at singhsabha.net. Once we've checked it, you",
    "can pay the deposit online to confirm your booking.",
]:
    c.drawString(M, y, line)
    y -= 14

full = W - 2 * M
half = (full - 16) / 2

y -= 18
y = step(1, "The couple", y)
field("bride_name", "Bride's full name", M, y, half)
y = field("groom_name", "Groom's full name", M + half + 16, y, half)
field("bride_address", "Bride's address", M, y, half)
y = field("groom_address", "Groom's address", M + half + 16, y, half)

y -= 4
y = step(2, "Contact person", y)
c.setFont(REG, 9)
c.setFillColor(MUTED)
c.drawString(M, y + 6, "A family member we can reach about the day.")
y -= 10
third = (full - 32) / 3
field("contact_name", "Full name", M, y, third)
field("contact_phone", "Phone number", M + third + 16, y, third)
y = field("contact_email", "Email", M + 2 * (third + 16), y, third)

y -= 4
y = step(3, "Langar", y)
c.setFont(REG, 9)
c.setFillColor(MUTED)
c.drawString(M, y + 6, "Who will provide Langar? Tick one.")
y -= 14
checkbox("langar_gurdwara", "The Gurdwara (basic Langar)", M, y)
checkbox("langar_family", "Our family", M + half + 16, y)
y -= 34

y = step(4, "Anything else?", y)
field("comments", "Additional comments (optional)", M, y, full, h=96, multiline=True)

c.showPage()

# ---------------------------------------------------------------- page 2
header(2)
y = H - 112
y = step(5, "Rules and guidelines", y)

rules = [
    ("Eligibility and booking", [
        "Both the bride and groom must be Sikh and/or accept Sri Guru Granth Sahib Ji as their eternal Guru.",
        "A consultation with Gurdwara representatives may be required.",
        "Bookings must be made at least 4 weeks in advance.",
        "Government-issued ID copies of both the bride and groom are required.",
        "One parent or guardian from each family must be listed on this form.",
        "The deposit is paid online once we've accepted this form.",
    ]),
    ("Dress code", [
        "Head coverings are mandatory for everyone inside the Gurdwara Sahib.",
        "Attire must be modest and respectful. No Kalgi or Sehra inside the Gurdwara.",
        "No revealing or Western-style wedding outfits are permitted in the Darbar Sahib.",
    ]),
    ("Timings", [
        "Please arrive on time. Late arrivals may lead to a shortened or cancelled ceremony.",
    ]),
    ("Decor and setup", [
        "No flower petals, confetti, candles, or any décor that obstructs Sri Guru Granth Sahib Ji.",
        "All external décor vendors must be pre-approved by the Gurdwara Committee.",
    ]),
    ("Music and photography", [
        "Only Gurbani Kirtan is permitted in the Darbar Hall.",
        "Respectful, quiet photography is allowed. Drones are strictly prohibited indoors.",
    ]),
    ("Langar", [
        "Must be coordinated with the Langar Committee.",
        "Only vegetarian food is allowed.",
        "Alcohol, meat, and tobacco are strictly prohibited on Gurdwara grounds.",
    ]),
    ("Prohibited", [
        "No alcohol, drugs, smoking, or dowry exchanges.",
        "No loud music or dhol inside or outside the Gurdwara Sahib without explicit approval.",
    ]),
]

for title, items in rules:
    c.setFont(BOLD, 9.5)
    c.setFillColor(INK)
    c.drawString(M, y, title)
    y -= 13
    c.setFont(REG, 9)
    c.setFillColor(MUTED)
    for item in items:
        c.circle(M + 4, y + 3, 1.2, stroke=0, fill=1)
        c.drawString(M + 12, y, item)
        y -= 12
    y -= 6

y -= 10
y = step(6, "Acknowledgement", y)
c.setFont(REG, 9.5)
c.setFillColor(MUTED)
c.drawString(M, y + 4, "We agree to follow these rules and uphold the sanctity of the Gurdwara Sahib during the Anand")
c.drawString(M, y - 9, "Karaj ceremony. List the bride, the groom and one parent or guardian from each family, with a")
c.drawString(M, y - 22, "phone number we can reach each of them on.")
y -= 13
y -= 34

cols = [("Role", 120), ("Full name", 190), ("Phone", 120), ("Date", full - 120 - 190 - 120)]
row_h = 34
c.setFont(BOLD, 8.5)
c.setFillColor(MUTED)
x = M
for name, w in cols:
    c.drawString(x + 6, y, name)
    x += w
y -= 8
c.setStrokeColor(LINE)
c.setLineWidth(0.75)
c.roundRect(M, y - 4 * row_h, full, 4 * row_h, 4, stroke=1, fill=0)
for i, (role, key) in enumerate([
    ("Bride", "bride"),
    ("Groom", "groom"),
    ("Bride's parent or guardian", "bride_guardian"),
    ("Groom's parent or guardian", "groom_guardian"),
]):
    top = y - i * row_h
    if i:
        c.line(M, top, M + full, top)
    c.setFont(REG, 9)
    c.setFillColor(INK)
    words = role.split(" ", 1)
    if len(words) == 2 and "guardian" in role:
        c.drawString(M + 6, top - 15, words[0] + " parent")
        c.drawString(M + 6, top - 26, "or guardian")
    else:
        c.drawString(M + 6, top - 21, role)
    x = M + cols[0][1]
    form.textfield(name=f"{key}_signer_name", tooltip=f"{role}: full name", x=x + 4, y=top - row_h + 7,
                   width=cols[1][1] - 8, height=20, borderWidth=0, fillColor=FILL, textColor=INK,
                   fontName=REG, fontSize=10)
    x += cols[1][1]
    form.textfield(name=f"{key}_phone", tooltip=f"{role}: phone number", x=x + 4, y=top - row_h + 7,
                   width=cols[2][1] - 8, height=20, borderWidth=0, fillColor=FILL, textColor=INK,
                   fontName=REG, fontSize=10)
    x += cols[2][1]
    form.textfield(name=f"{key}_date", tooltip=f"{role}: date", x=x + 4, y=top - row_h + 7,
                   width=cols[3][1] - 8, height=20, borderWidth=0, fillColor=FILL, textColor=INK,
                   fontName=REG, fontSize=10)
    c.setStrokeColor(LINE)
edge = M
for _name, w in cols[:-1]:
    edge += w
    c.line(edge, y, edge, y - 4 * row_h)

c.showPage()
c.save()
print("wrote", OUT)
