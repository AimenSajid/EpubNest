# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Stack

Rails 8.1 on Ruby 4.0, SQLite, Propshaft + importmap + Hotwire + Tailwind v4 via `tailwindcss-rails` (no Node build step). Tests use **RSpec** (`rspec-rails ~> 8.0`). The reader uses **epub.js 0.3.93** and **JSZip 3.10.1**, saved as their prebuilt UMD files in `vendor/javascript`, not split builds from `bin/importmap pin`. jspm's version needs 18 pins, one with a `#` in its URL. Each UMD file sets a global, so `reader_controller.js` imports `"jszip"` before `"epubjs"`, then uses `window.ePub`. Uploaded EPUBs use **Active Storage** on local disk (`config/storage.yml`: `storage/`, and `tmp/storage` in test) and `rubyzip` to read their metadata. The app was generated lean, so it has no Minitest, Solid Cache/Queue/Cable, Action Cable, Action Text, mailers, jbuilder, Kamal, Thruster or Docker. Those frameworks are commented out in `config/application.rb`. It follows the patterns of the Posts app (`~/projects/Day4/blog_app`).

## Commands

```bash
bin/dev                                    # foreman: rails server + Tailwind watcher (Procfile.dev)
bin/rails tailwindcss:build                # one-off CSS build into app/assets/builds (gitignored)
bin/rails db:migrate
bundle exec rspec                          # full suite; add a path or path:line for one file or example
bin/rubocop                                # rubocop-rails-omakase
bin/ci                                     # setup, rubocop, bundler-audit, importmap audit, brakeman, rspec
```

## Domain

- `User` (name, email, password via `has_secure_password`) `has_many :books` and `:sessions`, both `dependent: :destroy`.
  - Changing the password saves with the `:password_change` context, which adds a presence validation on `password`: `has_secure_password` silently ignores a blank one. `password_challenge` (the current password) is checked by `has_secure_password` and labelled "Current password" in `config/locales/en.yml`.
  - Reader settings: `reader_font` (`READER_FONTS`: serif / sans / mono), `reader_font_size` (`READER_FONT_SIZES`, 80..200, percent) `reader_theme` (`READER_THEMES`: system / light / sepia / dark) and `reader_flow` (`READER_FLOWS`: paged / scroll). They default to serif, 100, system and paged.
- `Book` (title, author, read, location, progress) `belongs_to :user`, `has_many :bookmarks, dependent: :destroy`, `has_one_attached :epub` and `has_one_attached :cover`. `read` defaults to false.
  - `location` is where the reader stopped (an EPUB CFI) and `progress` is the percentage read (0–100, default 0).
  - A `before_save` sets `read` when `progress` changes to 100. So reaching the end marks the book read, but a book marked unread by hand stays unread while it sits at 100%.
  - On create, `read_metadata` opens the EPUB with rubyzip, follows `META-INF/container.xml` to the package file, and fills `title` from `dc:title` (falling back to the filename) and `author` from `dc:creator`.
  - The file must be `application/epub+zip` or `application/zip` (Marcel sees some EPUBs as plain zips), at most `MAX_EPUB_SIZE` (50 MB, which the error message is built from), and readable. One custom validation gives one message per problem.
  - `read_metadata` also attaches the cover image, if any: EPUB 3 marks it in the manifest (`properties="cover-image"`), EPUB 2 names its manifest id in `<meta name="cover">`. Its href is relative to the package file. Only `COVER_CONTENT_TYPES` (jpeg, png, gif, webp) up to `MAX_COVER_SIZE` (5 MB) are taken; a missing or odd cover leaves the book without one rather than making it unreadable.
  - `read_metadata` also copies the blob's checksum into `epub_checksum`. The same file can be in a library only once ("File is already in your library"), but different users, or different editions, are fine.
  - Scopes `recent`, `unread` and `already_read` (not `read`, because that would clash with the attribute), and `filtered(name)`, which maps `?filter=unread|read` (`FILTERS`) to a scope and any other value to `all`. `byline` falls back to "Unknown author".
- `Bookmark` (location, label, progress, note) `belongs_to :book`: a page saved inside a book.
  - `location` is the page's CFI, `label` the chapter and first words (filled in by the reader), `progress` the page's percentage, `note` optional.
  - The same page can be bookmarked once per book ("This page is already bookmarked", via the locale's `bookmark.location: "This page"`).
  - `in_reading_order` orders by `progress`; `as_json` gives only `id location label progress note`.
- `Session` (user_agent, ip_address) `belongs_to :user`, with one row per signed-in browser.

Rules are enforced at all three layers:

| Field | Form | Model | DB |
|---|---|---|---|
| `users.name` | `required`, `maxlength` 50 | presence, length ≤ 50 | `null: false`, CHECK ≤ 50 |
| `users.email` | `required`, `maxlength` 255 | presence, format, uniqueness, length ≤ 255; normalized with strip + downcase | `null: false`, unique index, CHECK ≤ 255 |
| `users.password_digest` | `required`, `maxlength` 72 | `has_secure_password` | `null: false` |
| `users.reader_font` | `<select>` of `READER_FONTS` | inclusion | `null: false`, default "serif", CHECK IN list |
| `users.reader_font_size` | A− / A+ clamped to the range in JS | integer in 80..200 | `null: false`, default 100, CHECK BETWEEN 80 AND 200 |
| `users.reader_theme` | `<select>` of `READER_THEMES` | inclusion | `null: false`, default "system", CHECK IN list (sepia added 2026-11-18) |
| `users.reader_flow` | `<select>` of `READER_FLOWS` | inclusion | `null: false`, default "paged", CHECK IN list |
| `books.title` | `required`, `maxlength` 255 (edit form) | presence, length ≤ 255 | `null: false`, CHECK ≤ 255 |
| `books.author` | `maxlength` 255 | length ≤ 255 | CHECK ≤ 255 (nullable) |
| `books.epub` | `required`, `accept=".epub,application/epub+zip"` | attached, EPUB type, ≤ 50 MB, readable | — |
| `books.read` | — | — | `null: false`, default false |
| `books.location` | — (set by the reader) | length ≤ 1000 | CHECK ≤ 1000 (nullable) |
| `books.progress` | — (set by the reader) | integer in 0..100 | `null: false`, default 0, CHECK BETWEEN 0 AND 100 |
| `books.epub_checksum` | — (set from the file) | not already in this user's library | `null: false`, CHECK ≤ 255, unique index on `[user_id, epub_checksum]` (it also serves `user_id` lookups) |
| `books.cover` | — (from the EPUB) | jpeg / png / gif / webp, ≤ 5 MB, or skipped | — |
| `bookmarks.location` | — (set by the reader) | presence, length ≤ 1000, unique per book | `null: false`, CHECK ≤ 1000, unique index on `[book_id, location]` (it also serves `book_id` lookups) |
| `bookmarks.label` | — (set by the reader) | presence, length ≤ 255 | `null: false`, CHECK ≤ 255 |
| `bookmarks.progress` | — (set by the reader) | integer in 0..100 | `null: false`, default 0, CHECK BETWEEN 0 AND 100 |
| `bookmarks.note` | `maxlength` 1000 | length ≤ 1000 | CHECK ≤ 1000 (nullable) |

SQLite ignores `limit:`, which is why lengths are CHECK constraints.

## Web layer

- **Everything is private.** A user only ever sees their own books. Signed-out visitors to `/` get `books/welcome` ("New here? Sign up to start your library.", with Sign up as the primary button and Sign in beside it) instead of a redirect. As the one public page, it carries the meta description and Open Graph tags (through `content_for :head`). Every other page except sign-in and sign-up requires sign-in.
- `root` is `books#index`, titled "My library": `Current.user.books.with_attached_cover.recent.filtered(params[:filter])` with All / Unread / Read tabs.
- `BooksController` (HTML only) has index/new/create/edit/update/destroy plus `file`, `cover`, `read`, `toggle_read` and `progress`. There is no show page: a card opens the reader, and create, update and destroy all redirect to the library.
  - Create takes only the EPUB (`expect_form(:book, [ :epub ])`); edit changes only title and author.
  - `progress` (`PATCH /books/:id/progress.json`) saves `location` and `progress` from the reader.
    - It, `UsersController#update` and `BookmarksController` create/update use `ApplicationController#save_from_json(record, attributes)`, which is JSON only: 201 with the record when it was new, 204 otherwise, or 422 with `{ "error": full messages }`, the same shape as `ErrorHandling`, so the reader reads every failure one way.
  - `file` checks ownership with `set_book`, then redirects to `@book.epub.url(expires_in: 5.minutes)` (`ActiveStorage::SetCurrent` supplies the host). Active Storage serves EPUBs as attachments whatever disposition you ask for, since they aren't on its inline list; epub.js fetches it in the background, so that doesn't matter.
    - Active Storage streams the file from there, so a 50 MB book never sits in app memory, and a shared link is useless after 5 minutes.
    - Don't link to `rails_blob_path`: those signed URLs never expire.
    - The redirect can't use `fresh_when`, because a cached 302 would point at an expired link. The reader downloads the whole EPUB once per open.
  - `cover` does the same for the card's cover image, redirecting to its `:thumb` variant (`resize_to_limit: [ 400, 600 ]`, twice the widest a cover is shown). Active Storage makes it with `image_processing` + libvips on the first request and stores it (404 when there's none). The server needs `libvips42t64`.
- `BookmarksController` (JSON only: the routes default to `format: :json`) has create, update (the note only) and destroy under `/books/:book_id/bookmarks`. `set_book` is `Current.user.books.find`, then `@book.bookmarks.find`, so someone else's book or bookmark is a 404. Create permits `location`, `label` and `progress`; a racing duplicate hits the unique index and `duplicate_message` "This page is already bookmarked." (409). There's no index: the read page passes the book's bookmarks in as a Stimulus value.
- `SessionsController` also has `edit_password` / `update_password` at `GET/PATCH /session/password` (linked from the Account page), for the signed-in user (`Current.user`, no id in the URL).
  - The form asks for the current password (`password_challenge`), the new one and a repeat, each `required` and `maxlength` 72.
  - One transaction saves with `context: :password_change` and destroys the user's other sessions, so every other browser is signed out and this one stays signed in. "Your password was changed." redirects to the Account page; a failure re-renders the form with 422.
  - It has its own rate limit (10 per 3 minutes, `name: "password"`), since it checks the current password.
- `ApplicationHelper#filter_tab` builds the library's All / Unread / Read tabs with `url_for(filter:)`.
- Routes: `resource :session, only: %i[ new create destroy ]` plus `password`; `resources :books, except: :show` plus `file`, `cover`, `read`, `patch :toggle_read` and `patch :progress` member routes and nested `bookmarks`; `resource :user, only: %i[ show update destroy ]` (singular, `/user`); sign-up at `GET/POST /sign_up` (`RegistrationsController`).
- `/user` is the signed-in user's Account page (name, email, Change password, and a separate Delete account section that names what's lost). `DELETE /user` needs the current password (`expect_form(:user, [ :password_challenge ])`, checked with `authenticate`); a wrong one re-renders the page with 422 and "Current password is invalid". It has its own rate limit (10 per 3 minutes, `name: "delete_account"`). `PATCH /user.json` saves the reader settings (only those four are permitted) and answers 204, or 422 with the errors; the reader calls it with the CSRF token. `UsersController` uses `@user = Current.user`, and the URL has no id, so nobody can reach another user's account.
- Ownership is enforced by scoping: `set_book` is `Current.user.books.find(id)`. Someone else's record raises `RecordNotFound` and is handled like a missing one, so the app doesn't reveal it exists.
  - There is no separate owner guard and no `current_user?` helper.
  - Params never include `user_id`; new records are built with `Current.user.books.build`.
- `toggle_read` sets `read` to the `read` param the button sends (`!book.read?`) rather than flipping it, so a second click from a stale tab can't undo the first. It then `redirect_back_or_to` the page the button was on with "Marked as read." / "Marked as unread.".
- Saves and deletes use the non-bang methods with if/else. Bang methods appear only inside transactions, where a rollback needs them:
  - sign-up creates the user and its session together;
  - account deletion (after the password check) destroys the user (and its books) and the session together, with `terminate_session!` last because a rollback can't restore the cookie. It then redirects to sign-in.
- JSON is only for the reader's own saves (progress, settings, bookmarks). Signed out, `request_authentication` answers 401 to JSON. Auth is the session cookie, so writes need the CSRF token (`X-CSRF-Token` from the meta tag). There are no API tokens and no Jbuilder.
- A Content-Security-Policy (`config/initializers/content_security_policy.rb`) allows only same-origin scripts. The importmap's inline scripts carry a nonce kept in the session (`session[:csp_nonce]`), not `session.id`, which a first visit doesn't have yet, and not per request, because Turbo keeps the first page's policy. Styles allow `'unsafe-inline'` and `blob:` (the progress bars' inline widths, and epub.js's styles and the book's CSS in its iframe, which inherits the policy); images and fonts allow `data:` and `blob:`. A new inline `<script>` needs `nonce: true`.
- Views:
  - `books/read` is the reader: a `reader` Stimulus controller (`app/javascript/controllers/reader_controller.js`) with Previous / Next buttons, ← / → keys and a Chapters menu.
    - epub.js downloads the whole EPUB once from `file_book_path` (`openAs: "epub"`, since that URL has no `.epub` extension) and renders it one page at a time in a sandboxed iframe, with the book's scripts disabled. Each iframe gets the page's title (the book's) as its `title` on `rendered`, so screen readers can name it. An sr-only `h1` holds the title.
    - Focus inside the book's iframe matches no selector on the page (not even `:focus-within`), so `markFocus` (on keydown, focusin and pointerdown) sets `data-focused` on the viewer while it holds focus, and the viewer draws the usual focus ring. A mouse click into the book doesn't set it.
    - The page has no site header (it sets `content_for :reader_theme`, which the layout checks), so the book fills the screen: on a phone straight on the page, edge to edge; from `sm` up in a card.
    - While epub.js opens the book, its place says "Opening *Title*…". A rejection shows "This book couldn't be opened. The file may be damaged.", and 20 s without opening (`SLOW_OPEN`; a broken file can leave epub.js waiting forever) shows "This book is taking a long time to open.", both with Try again / Back to library. A late open still hides it.
    - The toolbar is one quiet row: Library (only its arrow under 400 px, so the chapter name has room), Chapters (which follows the page: `relocated` selects the last chapter starting before the page ends), Bookmark this page (an icon with `aria-pressed`), the Bookmarks menu, and **Aa** ("Reading settings"), a menu holding Font, Size (smaller / % / larger), Layout (Paged / Scroll) and Theme (System / Light / Sepia / Dark). Both menus are `<details>` closed on an outside click or Escape by `menu_controller.js`. Each change applies at once and is saved with `PATCH /user.json`.
      - The page renders with the saved values: Stimulus values, and `data-theme` on `<html>` (from `content_for :reader_theme`). Turbo keeps `<html>` between pages, so `disconnect` removes it.
      - A failed save is ignored, because the setting has already applied.
    - Paged / Scroll map to epub.js's `paginated` and `scrolled-doc` flows (`FLOWS`).
      - Scroll mode scrolls one chapter; Prev / Next and ← / → move between chapters.
      - Changing the flow rebuilds the rendition with `render(place)` at the current CFI, reusing the downloaded book, because epub.js's `rendition.flow()` doesn't switch an open rendition cleanly.
      - The viewer hides `.epub-container`'s horizontal overflow with an important arbitrary variant: epub.js sets overflow inline, and in Scroll mode the scrollbar would make the full-width book scroll sideways.
    - The theme is `data-theme` on `<html>`, so the whole reader page follows it, toolbar and Previous / Next included. `application.css` maps light / dark to a `color-scheme`, so the `light-dark()` colours follow, and sepia to light with its own paper, page, ink, muted, rule and edge colours. "System" matches no rule, so it follows the OS. The card holds the padding; epub.js measures the unpadded `viewer` inside it.
    - The page is capped at `max-w-2xl`, about 65–75 characters a line at 100%.
    - `styleBook` injects CSS into the book with `rendition.themes.default`:
      - a transparent page, and the book box's computed text colour and the chosen font stack on every element, with `!important` to beat the book's CSS;
      - the same `color-scheme` on the iframe's `html` (sepia counts as light), since a browser paints an iframe whose scheme differs from its page with an opaque background;
      - a 1.6 line height on paragraphs, list items and quotes;
      - the size, through `themes.fontSize`.
      - The font stacks are `FONTS` in the controller, one per `User::READER_FONTS` name.
    - Reflowed text keeps its old scroll offset, which points at another page or past the end. So after a font, size or mode change, `restyle` re-`display`s the CFI where you were.
      - That place is kept across several changes in a row, so they don't creep back a page each.
      - Prev, Next or a chapter jump clears it.
    - Progress:
      - The reader opens at the saved `location`.
        - `render` displays it twice: the first display measures the chapter before its styles settle, which in Scroll mode lands above the place.
      - On `relocated`, it saves `{ location, progress }` with `PATCH /books/:id/progress.json`.
        - The save is debounced by about one second.
        - It also saves straight away, with `keepalive`, on `disconnect` and when the tab is hidden (`visibilitychange@document->reader#leave`).
        - It skips a save when nothing changed.
      - `progress` is 100 at the end, otherwise `book.locations.percentageFromCfi`.
        - The location index comes from `locations.generate(1600)` after the book shows, cached in `localStorage` under `locations:<progress url>`.
        - Until it's ready, only the location is sent.
    - Bookmarks:
      - "Bookmark this page" adds a bookmark for the page showing, or removes the one on it. `aria-pressed` fills the button when any bookmark lies between the page's start and end CFIs (`ePub.CFI#compare`), because reflowed text moves page breaks.
      - Adding waits for the location index (`locationsReady`), since the list is in reading order by %. The label is the last contents entry that starts before the page (one file can hold several chapters) plus the page's first 60 characters.
      - The Bookmarks menu (`<details>`) lists label and %, jumps to a bookmark, saves its note on `change` and removes it. Rows are cloned from a `<template>` in the view; `this.bookmarks` is the list in memory.
      - Messages show under the book for 5 seconds (`say`), then the position comes back: "Bookmark added.", "Bookmark removed." (with an Undo button for 8 seconds, which adds it back as a new bookmark with its note), "Note saved.", or the server's error / "… couldn't be … Please try again.".
    - Keys pressed while the book has focus fire inside its iframe, so `rendition.on("keydown")` forwards them to `turn` too. Touches do the same: in Paged mode a sideways swipe of at least 50 px (`SWIPE`) turns the page.
    - Between Previous and Next the `status` line shows the position ("Chapter III · 34%", the % once the location index is ready), announced politely; a message replaces it for a while (see Bookmarks).
    - The page sets `turbo-cache-control: no-cache`, and `disconnect` destroys the book, so a Turbo restore never shows a dead reader.
  - `books/_book` is the card in the library. Its title's `::after` layer stretches over the card and opens the reader. The read toggle, Edit and Delete sit in an Options menu above that layer with `relative z-10`; with a mouse (`pointer-fine:`) it shows on hover or focus, and its button has a 44 px hit area. Read books are dimmed and show a "Read" badge, except in the Read tab. Each card has a decorative progress bar and an sr-only "42% read" (or "Not started" when there's no location). Titles that appear twice get `added_on` ("Added 12 November 2026"), in the grid and in Continue reading, where 0% reads "Just started". The delete confirm mentions bookmarks and notes; an empty filter tab says "No unread books." / "No read books yet." with a link to all. The cover sits on the left (`image_tag cover_book_path(book)`, lazy, decorative `alt=""`), or a plain placeholder block without one.
  - `shared/_errors` lists form error messages with no summary heading. A field that failed validation gets `aria-invalid="true"` from `config.action_view.field_error_proc` (in `config/application.rb`, instead of Rails' wrapping div), and `.input` turns its border red for it. `password_confirmation` is labelled "Repeat password" in `en.yml`, like the forms.
  - External links open with `target="_blank" rel="noopener"`.

## Styling

**For any UI work, follow `DESIGN.md` (the design source of truth) and `design/taste.md` (the bans and decisions), and Impeccable's rules.** Colors, fonts, sizes, spacing, radius and shadows come from tokens, never hardcoded values in views. Design-only pages (comparison pages, the component sheet) are development-only routes, never linked from the real UI.

`app/assets/tailwind/application.css` holds the "Lending desk" tokens (warm paper, plum accent) as `@theme` values: colors `paper`, `page`, `ink`, `muted`, `rule`, `edge` (borders that must be seen), `blank` (missing cover), `accent`, `accent-deep`, `on-accent` and `danger` (destructive and errors only); radii `box` / `inner` / `cover`; shadows `card` / `lift`; `--ease-out`.
- **Dark mode:** each color is `light-dark(light, dark)`, and `:root` has `color-scheme: light dark`. So the OS setting picks the values, and any element can force one with its own `color-scheme` (the reader's Light / Dark). Views never use `dark:` variants.
- **Component classes** (`@apply`): `btn` (secondary), `btn-primary`, `btn-quiet`, `btn-danger`, `btn-small`, `label`, `input`, `card`, `link`, `meta`, `badge`, `tabs` / `tab` / `tab-active` (segmented control), `nav-link` / `nav-link-active`, `menu-item`, `empty`, `flash` / `flash-alert`, `cover` / `cover-blank` / `cover-blank-title`, `progress` / `progress-fill`. `btn-small`, `menu-item`, `tab` and `nav-link` grow to 44 px under a finger (`pointer-coarse:`). The reader's themes are `[data-theme]` rules at the end of the file.
- **Fonts:** Lora (headings, via `font-serif`) and Figtree (everything else, `font-sans`, the body default), self-hosted from `app/assets/fonts` so no request goes to Google.
- **Component sheet:** `/design-lab/components` (development only, `DesignLabController`) shows every piece in light and dark. Its sample books are `design/samples/books.json`; covers come from `tmp/design-lab/covers` when present.
- **Class names:** build them from literal strings, never interpolated fragments, so Tailwind's scanner finds them.

## Errors

- `ErrorHandling` (included in `ApplicationController`) rescues:
  - `RecordNotFound`: a bad or missing id redirects home.
  - `RecordNotUnique`: two submits racing past the uniqueness validation redirect back with `duplicate_message`. It defaults to "That book is already in your library."; `BookmarksController` overrides it.
  - `ParameterMissing`: via `expect_form`, an all-blank form redirects back with "You can't submit an empty form."
  - `InvalidAuthenticityToken`: an expired form redirects home.
- Every handler goes through `respond_with_error(message, status, back:)`. JSON requests get `{ "error": message }` with 404, 409, 400, 422 or 500 respectively; browsers are redirected back (`back: true`) or home.
- A `StandardError` catch-all is registered in production only. On `/` it renders `public/500.html` to avoid a redirect loop.
- Unknown URLs hit the catch-all route `errors#not_found` (JSON gets 404), which is last in the routes and excludes `/rails/*`.

## Authentication

Built from `bin/rails generate authentication` and adapted as in the Posts app:
- The column is `email`, and sign-in uses `User.authenticate_by(email:, password:)`.
- Session helpers are the bang versions, `start_new_session_for!` and `terminate_session!`.
- Sign-in and sign-up are each rate limited to 10 attempts per 3 minutes.
- Every action requires sign-in unless it opts out with `allow_unauthenticated_access`. Only books index (which renders the welcome page when signed out), registrations, sessions new/create and errors not_found opt out.
- Changing the password signs out every other browser (see Web layer).
- There is no password reset: the generator's `PasswordsController`, its views and routes were deleted. Don't re-run the generator; it overwrites `User` and the users migration.

## Specs

- **Conventions:** read `.claude/spec-conventions.md` before writing or changing specs. The `project-spec-writer` skill in `.claude/skills/` does this for you. Both were copied from the Posts app, and rules tagged `[stated]` win over everything except RuboCop.
- **Spec types:** only model specs (`spec/models`) and request specs (`spec/requests`), always with an explicit `type:`.
- **Test data:** no FactoryBot or fixtures. Use `build_user`, `create_user`, `build_book`, `create_book`, `build_bookmark`, `create_bookmark` and `sign_in` from `spec/support/helpers.rb`.
  - `epub_upload(title:, author:, filename:, container:, cover:)` builds a tiny EPUB on the fly (`container: false` makes an unreadable one; `cover: :epub3` or `:epub2` adds `SpecHelpers::PNG` as its cover). Each call gets its own `dc:identifier`, so two calls are never duplicates; reuse one upload to make a duplicate. Don't name a `let` `upload`: it would hide the helper's private `upload` method. `pdf_upload` is a non-EPUB. The helper turns off rubyzip's Zip64 headers so Marcel detects the result as `application/epub+zip`.
  - Uploads land in `tmp/storage`, which `rails_helper` deletes after the suite. Jobs use the `:test` adapter, so Active Storage's analyze/purge jobs don't run.
- **Each scenario once, about 1 : 1 with app code** by line count:
  - `spec/requests/access_spec.rb` tests what every page shares, once each: signed out (HTML redirect and JSON 401), someone else's record (HTML not-found redirect for a book, JSON 404 for a bookmark), an unknown URL, an empty form, the CSP nonce on a first visit, and the duplicate-upload race (the one place a stub is used).
  - Resource specs don't repeat those per action.
  - Validations live in model specs. Each form's request spec has one 422 example.
  - Rules that apply to several fields share an example, and each model has one example proving its DB constraints (NOT NULL, CHECKs, unique indexes) with validations skipped.
  - `errors_on(record, attribute)` in the helpers validates the record and returns that attribute's errors.
- **Coverage:**
  - models: `User` (presence, email uniqueness, name length at 50 and 51, a blank new password when changing it, reader settings' defaults, allowed values and size range), `Bookmark` (presence, limits, one per page per book, reading order), `Book` (metadata and its fallbacks, the cover both ways and none, file checks, title and author at 255 and 256, location and progress limits, marking read at 100, duplicates, `recent` and `filtered`), each with its DB constraints;
  - books: the library (cards with their progress and cover, a filter tab), the welcome page, `file` (download and 5-minute expiry), `cover` (image, or 404 without one), the reader page with saved settings, place and bookmarks, upload, edit, delete, toggle_read (including a stale tab), and `PATCH /books/:id/progress.json` (success, 422);
  - bookmarks: create (201, duplicate 422), update (note only, 204), destroy (204);
  - sessions: sign-in (back to the page you asked for, or a wrong password), sign-out, the change password form, a change (other browsers signed out, this one kept) and a wrong current password (422);
  - users: the account page, `PATCH /user.json` (success ignoring other fields, 422), and account deletion with its books and their bookmarks, or a wrong password (422).
  - registrations: sign-up (account and session created, 422), and the sign-up page when already signed in.
- **Not covered:** the rescue branches when a session can't be saved or destroyed (they'd need stubs). Rate limits can't trip in specs, because the test env's cache store is `:null_store`.

## Plan

The app was built in increments. Each one is a working, specced slice that ends with `CLAUDE.md` and `README.md` updated, `bin/ci` passing and a commit. Ask before adding features beyond this list.

### Done
1. Upload an EPUB to the library: Active Storage, metadata read with rubyzip.
2. Read a book in the browser with epub.js.
3. Library cards open the reader, so there's no show page.
4. Mark a book read or unread, with All / Unread / Read tabs.
5. Reader settings: font, size, light / dark / system, and paged / scroll (5b), saved on the user.
6. Progress: reopens where you stopped, shows a percentage, and marks the book read at 100%.
7. Bookmarks inside a book, with notes.
8. Covers taken from the EPUB. Summaries (`dc:description`) were skipped on 2026-10-12 and can be picked up later.
9. Change password, which signs out every other browser.
10. Links removed, so it's only a reading app.
11. Styling pass (2026-11-18): the "Lending desk" design (DESIGN.md, design/taste.md, `/design-lab/components`), a sepia reader theme, and the reader's Aa menu. A fresh-session `/impeccable critique` (2026-11-18, 24/40, `.impeccable/critique/`) was followed on 2026-11-19 by harden, layout, clarify, adapt, distill and polish passes, and an `audit` (17/20, `.impeccable/audit/`) whose P1s are fixed. The reader h1 and the focus ring in the book were fixed on 2026-11-28, with a CSP. Its other P2s were fixed on 2026-12-11: `btn-small` is 44 px wide under a finger, the reader toolbar and library tabs wrap at 200% text, the Aa menu is capped to the screen, and covers are served as thumbnails. Still open: with the root font size doubled at tablet width (how the audit simulates 200% text), the three Continue reading cards are too narrow for their covers; real browser zoom switches to the phone strip there, so it was left.

Dropped on 2026-11-13: making the app installable (PWA, Add to Home Screen). The generator's `apple-mobile-web-app-capable` / `mobile-web-app-capable` meta tags were removed; the icons stay, for browser tabs and bookmarks.

### Left, in order
1. **Read aloud** (next) with the browser's Web Speech API (free, runs on the device).
   - It goes in a new `narrator_controller.js`, which reaches the reader through a Stimulus outlet. The reader gains a `pageText()` method, shared with `pageLabel`.
   - Voice and speed are saved per device in `localStorage`; there's no migration.
   - The sentence being read isn't highlighted.
   - It speaks one sentence at a time (`Intl.Segmenter`) and turns the page by itself at the end of each page.
   - Pause works by cancelling and remembering the current sentence, then speaking it again on resume.
   - It stops on `disconnect` and pauses when the tab is hidden. iOS Safari reads only while the page is on screen.
2. **Hosting on an Oracle Cloud Always Free VM.** Render's free tier has no persistent disk, and Cloudflare can't run Ruby. Live since 2026-12-11 at https://epubnest.duckdns.org (VM `epubnest`, 145.241.117.154); UptimeRobot is still to set up.
   - Hardening: SSH keys only, `fail2ban`, automatic security updates, Puma bound to `127.0.0.1`, `storage/` and `~/backups` mode 700, `master.key` mode 600.
   - The quota policy needs both `standard-a1-core-count` and `standard-a1-core-regional-count` (and the memory pair); the `zero` lines block both.
   - It must be free and never sleep, so free tiers that sleep or lose the disk (Render, Koyeb) are out.
   - The account is upgraded to Pay As You Go (decided 2026-12-07), because Oracle stops idle Always Free VMs on free accounts, and occasional visits don't count as use. Safeguards: a quota policy allowing only the free Ampere allowance and 200 GB of disk, and a $1 monthly budget alerting on actual spend at 10% ($0.10).
   - Ampere A1 VM running Ubuntu, with ports 80 and 443 opened in both the security list and `iptables`.
   - A DuckDNS subdomain, with Caddy getting HTTPS automatically. Puma runs under systemd with `APP_HOST`, which production adds to `config.hosts` (`/up` is excluded).
   - Production uses `database: storage/production.sqlite3`.
   - No per-user upload limit (decided 2026-12-07): a full disk could take the site down but can't cost money.
   - UptimeRobot (free) checks `/up` every 5 minutes and emails when it's down.
   - Nightly backups with `sqlite3 .backup` and a tarball of `storage/`, kept a week.
   - The deploy and update steps are in the README's Deploying section rather than a script.
3. **Offline reading (on hold).** It would need its own service worker. Without the app being installed, Safari clears a site's data after 7 days unused. Decide whether to keep it.

### Housekeeping
- The remote is `origin` (github.com/AimenSajid/EpubNest). Its history has no Claude co-author lines: on 2026-11-28 the Dependabot branches built on the old `main` were deleted, along with the local backup tags and `refs/original`. Closed PRs #1–#9 still reference the old commit `7e3edff` through `refs/pull/*`, which only GitHub Support can purge.
- This repo commits as `Aimen Sajid <aimensajid953@gmail.com>` (repo-local config); the global git identity stays the work email.
