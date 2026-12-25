# Design

Quiet, neutral and calm. Black, white and greys do the work; colour only carries meaning.
Modelled on [big-calendar](https://github.com/lramos33/big-calendar)'s "dot" style.

## Colour

- Surfaces: `bg-base-100` (page), `bg-base-200` (raised, hover, event chips), `border-base-300` (every border).
- Text: `text-base-content`, muted `/70` (body copy), `/60` (secondary), `/50` (hints, icons).
- Primary actions are black in light mode and white in dark mode (`btn-primary`). No brand colour.
- Colour is a signal, never a fill: a small dot (`Colour.dot_colour/1`) for event types and statuses,
  or the icon on an alert or flash (`Colour.icon_colour/1`); alerts themselves are neutral cards.
  Never coloured backgrounds, text, borders or badges.
  - green: done, confirmed, paid · yellow: waiting on someone · red: denied, overdue, errors · blue: info.
- Calendar blocks show booking status to staff by outline, not colour (`EventType.status_class/1`):
  dashed while awaiting payment, dashed and faded while pending approval. Hosts use `<.event_host>`: the
  family's name, the flag mark plus "The Gurdwara" for its own programmes, or a muted "Private booking".
- Avatars are a neutral circle (`bg-base-200`, `border-base-300`) with a soft animal mark. No rings
  or badges on it; a staff member's role shows in the account menu.
- Something still in progress gets a pinging dot (`animate-ping`), like LIVE and "Under review".
- Every screen must work in light and dark mode. Check both.

## Type

- Sentence case for everything: page titles, headings, modal titles, buttons, tabs and labels.
  Proper nouns keep their capitals (Anand Karaj, Guru Granth Sahib Ji, Akal Takht Sahib).
  Emails are the exception: their headings use title case.
- Page title: `text-3xl font-semibold tracking-tight`, then a `text-sm text-base-content/60` line under it.
- Section heading: `text-lg font-semibold`, or `text-sm font-semibold` for small labelled groups (Files, History).
- Body: `text-sm`. Long reading pages (About) use `text-base leading-7` for prose. Times and counts use `tabular-nums`.

## Layout

- Page widths: `max-w-sm` (log in, register), `max-w-lg` (settings), `max-w-3xl` (reading and lists:
  About, Notifications, booking pages), `max-w-5xl` (two columns with a side panel). Calendar, gallery
  and home use the full width.
- Pages stack sections with `space-y-6`. Cards and other outer containers (the calendar frame, lists, panels) are `rounded-lg border
  border-base-300`; things inside them (event blocks, rows, file chips, inputs) are `rounded-md`; lists inside a
  card use `divide-y divide-base-300` rows with `px-4 py-3 sm:px-6`.
- Log in, register and the error pages are standalone: no navbar, footer or logo. Just a heading, one line and the form or links.
- Stay usable at 390px wide: no sideways scrolling, and long text truncates.

## Buttons

- Main action: `btn btn-primary`. Secondary: `btn border-base-300` (also `<.button>` with no variant).
  Cancel: `btn btn-ghost`. Destructive: `btn btn-error`, always with a confirmation.
- In a row of buttons the main action is rightmost, the row is right-aligned, `gap-2`.
  Modal footers (`<.modal_footer>`) do this for you. Auth forms use full-width stacked buttons.
- Icons in buttons are `size-4` (Heroicons via `<.icon>`). No extra margins: the button's gap spaces them.
- Labels say what happens: "Send for review", "Mark complete", "Send back". Not "Submit" or "OK".

## Components (`components/core_components.ex`)

- `<.modal_frame>` / `<.modal_body>` / `<.modal_footer>` for every modal.
- `<.detail_list>` / `<.detail_item>` for label and value rows with an icon.
- `<.tab_nav>` for tabs with counts. `<.date_tile>` for the month and day tile on lists.
- `<.flash>`: auto-closes with a shrinking bar. `<.turnstile>`: the "Let us know you're human" field.
- `<.animal_avatar>` for people.

## Icons

- Icons sit bare beside their text, never in a tinted square or circle: `size-4` in buttons and
  rows, `size-5` leading a list row or card, muted `text-base-content/60` (hints and trailing
  arrows `/50`). Colour only via `Colour.icon_colour/1` when the icon carries a status.
- Circles are only for things in a sequence: timeline markers (`size-6`/`size-7`, `border-base-300`,
  `bg-base-100`, a `size-3.5` icon), numbered steps, and avatars.
- A missing image thumbnail is a `rounded-md bg-base-200` box the same size as the image, with a muted icon.
- Empty states are a short muted sentence in the list's place, not a card or illustration.

## Writing

- Plain, warm and short. Say what happened and what happens next:
  "Request sent. We've emailed you a link to this page."
- Errors say how to fix it, or who to email (bookings@singhsabha.net) with the booking reference.
