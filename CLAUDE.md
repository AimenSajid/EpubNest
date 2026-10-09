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

- `User` (name, email, password via `has_secure_password`) `has_many :books`, `:links` and `:sessions`, all `dependent: :destroy`.
  - Reader settings: `reader_font` (`READER_FONTS`: serif / sans / mono), `reader_font_size` (`READER_FONT_SIZES`, 80..200, percent) `reader_theme` (`READER_THEMES`: system / light / dark) and `reader_flow` (`READER_FLOWS`: paged / scroll). They default to serif, 100, system and paged.
- `Book` (title, author, read) `belongs_to :user` and `has_one_attached :epub`. `read` defaults to false.
  - On create, `read_metadata` opens the EPUB with rubyzip, follows `META-INF/container.xml` to the package file, and fills `title` from `dc:title` (falling back to the filename) and `author` from `dc:creator`.
  - The file must be `application/epub+zip` or `application/zip` (Marcel sees some EPUBs as plain zips), at most `MAX_EPUB_SIZE` (50 MB, which the error message is built from), and readable. One custom validation gives one message per problem.
  - `read_metadata` also copies the blob's checksum into `epub_checksum`. The same file can be in a library only once ("File is already in your library"), but different users, or different editions, are fine.
  - `recent` scope; `byline` falls back to "Unknown author".
- `Session` (user_agent, ip_address) `belongs_to :user`, with one row per signed-in browser.
- `Link` (title, url, note, read) `belongs_to :user`. `note` is optional and `read` defaults to false.
- `Book` and `Link` both include the `Readable` concern (`app/models/concerns/readable.rb`). It adds the scopes `unread` and `already_read` (not `read`, because that would clash with the attribute), and `filtered(name)`, which maps `?filter=unread|read` to a scope and any other value to `all`.
- `Link` also has a `recent` scope. `Link#host` is used for display and falls back to the full URL if parsing fails.

Rules are enforced at all three layers:

| Field | Form | Model | DB |
|---|---|---|---|
| `users.name` | `required`, `maxlength` 50 | presence, length ≤ 50 | `null: false`, CHECK ≤ 50 |
| `users.email` | `required`, `maxlength` 255 | presence, format, uniqueness, length ≤ 255; normalized with strip + downcase | `null: false`, unique index, CHECK ≤ 255 |
| `users.password_digest` | `required`, `maxlength` 72 | `has_secure_password` | `null: false` |
| `users.reader_font` | `<select>` of `READER_FONTS` | inclusion | `null: false`, default "serif", CHECK IN list |
| `users.reader_font_size` | A− / A+ clamped to the range in JS | integer in 80..200 | `null: false`, default 100, CHECK BETWEEN 80 AND 200 |
| `users.reader_theme` | `<select>` of `READER_THEMES` | inclusion | `null: false`, default "system", CHECK IN list |
| `users.reader_flow` | `<select>` of `READER_FLOWS` | inclusion | `null: false`, default "paged", CHECK IN list |
| `books.title` | `required`, `maxlength` 255 (edit form) | presence, length ≤ 255 | `null: false`, CHECK ≤ 255 |
| `books.author` | `maxlength` 255 | length ≤ 255 | CHECK ≤ 255 (nullable) |
| `books.epub` | `required`, `accept=".epub,application/epub+zip"` | attached, EPUB type, ≤ 50 MB, readable | — |
| `books.read` | — | — | `null: false`, default false |
| `books.epub_checksum` | — (set from the file) | not already in this user's library | `null: false`, CHECK ≤ 255, unique index on `[user_id, epub_checksum]` (it also serves `user_id` lookups) |
| `links.title` | `required`, `maxlength` 255 | presence, length ≤ 255 | `null: false`, CHECK ≤ 255 |
| `links.url` | `required`, `maxlength` 2048, `pattern="https?://.+"` | presence, length ≤ 2048, anchored http/https format, uniqueness scoped to user; normalized with strip | `null: false`, CHECK ≤ 2048, unique index on `[user_id, url]` (it also serves `user_id` lookups, so there is no separate index) |
| `links.note` | `maxlength` 1000 | length ≤ 1000 | CHECK ≤ 1000 (nullable) |
| `links.read` | — | — | `null: false`, default false |

SQLite ignores `limit:`, which is why lengths are CHECK constraints.

## Web layer

- **Everything is private.** A user only ever sees their own books and links. Signed-out visitors to `/` get `books/welcome` (Sign in / Sign up buttons) instead of a redirect; every other page except sign-in and sign-up requires sign-in.
- `root` is `books#index`, titled "My library": `Current.user.books.recent.filtered(params[:filter])` with All / Unread / Read tabs.
- `BooksController` (HTML only) has index/new/create/edit/update/destroy plus `file`, `read` and `toggle_read`. There is no show page: a card opens the reader, and create, update and destroy all redirect to the library.
  - Create takes only the EPUB (`expect_form(:book, [ :epub ])`); edit changes only title and author.
  - `file` checks ownership with `set_book`, then redirects to `@book.epub.url(expires_in: 5.minutes)` (`ActiveStorage::SetCurrent` supplies the host). Active Storage serves EPUBs as attachments whatever disposition you ask for, since they aren't on its inline list; epub.js fetches it in the background, so that doesn't matter.
    - Active Storage streams the file from there, so a 50 MB book never sits in app memory, and a shared link is useless after 5 minutes.
    - Don't link to `rails_blob_path`: those signed URLs never expire.
    - The redirect can't use `fresh_when`, because a cached 302 would point at an expired link. The reader downloads the whole EPUB once per open.
- `links#index` at `/links`, titled "My links", shows `Current.user.links.recent.filtered(params[:filter])` with the same tabs. `ApplicationHelper#filter_tab` links to the current page (`url_for(filter:)`), so it serves both lists.
- Routes: `resources :books, except: :show` plus `file`, `read` and `patch :toggle_read` member routes; `resources :links` plus a `patch :toggle_read` member route; `resource :user, only: %i[ show update destroy ]` (singular, `/user`); sign-up at `GET/POST /sign_up` (`RegistrationsController`).
- `/user` is the signed-in user's Account page (name, email, Delete account). `PATCH /user.json` saves the reader settings (only those four are permitted) and answers 204, or 422 with the errors; the reader calls it with the CSRF token. `UsersController` uses `@user = Current.user`, and the URL has no id, so nobody can reach another user's account.
- Ownership is enforced by scoping: `set_book` / `set_link` are `Current.user.books.find(id)` / `Current.user.links.find(id)`. Someone else's record raises `RecordNotFound` and is handled like a missing one, so the app doesn't reveal it exists.
  - There is no separate owner guard and no `current_user?` helper.
  - Params never include `user_id`; new records are built with `Current.user.books.build` / `Current.user.links.build`.
- `toggle_read` (books and links) sets `read` to the `read` param the button sends (`!record.read?`) rather than flipping it, so a second click from a stale tab can't undo the first. It then `redirect_back_or_to` the page the button was on with "Marked as read." / "Marked as unread.".
- Saves and deletes use the non-bang methods with if/else. Bang methods appear only inside transactions, where a rollback needs them:
  - sign-up creates the user and its session together;
  - account deletion destroys the user (and its books and links) and the session together, with `terminate_session!` last because a rollback can't restore the cookie. It then redirects to sign-in.
- JSON: every `LinksController` action except `new`/`edit` also answers `.json` via `respond_to`; the HTML branches are unchanged.
  - The shape is `Link#as_json`: `id title url note read created_at updated_at` plus `host`, never `user_id`. No Jbuilder.
  - Success: index/show/update/toggle_read 200, create 201 with `Location`, destroy 204. Validation failures 422 with `@link.errors`.
  - Signed out: `request_authentication` answers 401 to JSON.
  - Auth is still the session cookie, so writes need the CSRF token (`X-CSRF-Token` from the meta tag). There are no API tokens.
- Views:
  - `books/read` is the reader: a `reader` Stimulus controller (`app/javascript/controllers/reader_controller.js`) with Previous / Next buttons, ← / → keys and a Chapters menu.
    - epub.js downloads the whole EPUB once from `file_book_path` (`openAs: "epub"`, since that URL has no `.epub` extension) and renders it one page at a time in a sandboxed iframe, with the book's scripts disabled.
    - The toolbar has a Font menu, A− / size / A+, a Paged / Scroll menu and a System / Light / Dark menu. Each change applies at once and is saved with `PATCH /user.json`.
      - The page renders with the saved values: Stimulus values, and `color-scheme` on the book's box.
      - A failed save is ignored, because the setting has already applied.
    - Paged / Scroll map to epub.js's `paginated` and `scrolled-doc` flows (`FLOWS`).
      - Scroll mode scrolls one chapter; Prev / Next and ← / → move between chapters.
      - Changing the flow rebuilds the rendition with `render(place)` at the current CFI, reusing the downloaded book, because epub.js's `rendition.flow()` doesn't switch an open rendition cleanly.
      - The viewer hides `.epub-container`'s horizontal overflow with an important arbitrary variant: epub.js sets overflow inline, and in Scroll mode the scrollbar would make the full-width book scroll sideways.
    - Light / Dark set `color-scheme` on the book's box only (the `viewer` target: `card text-ink`), so its own background and text resolve the palette's `light-dark()` colours for that scheme. The toolbar and Previous / Next always match the rest of the site. "System" leaves it to the OS.
    - `styleBook` injects CSS into the book with `rendition.themes.default`:
      - a transparent page, and the book box's computed text colour and the chosen font stack on every element, with `!important` to beat the book's CSS;
      - the same `color-scheme` on the iframe's `html`, since a browser paints an iframe whose scheme differs from its page with an opaque background;
      - the size, through `themes.fontSize`.
      - The font stacks are `FONTS` in the controller, one per `User::READER_FONTS` name.
    - Reflowed text keeps its old scroll offset, which points at another page or past the end. So after a font, size or mode change, `restyle` re-`display`s the CFI where you were.
      - That place is kept across several changes in a row, so they don't creep back a page each.
      - Prev, Next or a chapter jump clears it.
    - Keys pressed while the book has focus fire inside its iframe, so `rendition.on("keydown")` forwards them to `turn` too.
    - The page sets `turbo-cache-control: no-cache`, and `disconnect` destroys the book, so a Turbo restore never shows a dead reader.
  - `books/_book` is the card in the library. Like `links/_link`, its title's `::after` layer stretches over the card, but here it opens the reader. The read toggle, Edit and Delete sit above that layer with `relative z-10`. Read books are dimmed and show a "Read" badge.
  - `links/_link` is the card on the links page. The whole card opens the link's show page: the title's `::after` layer stretches over it. Only the site name opens the saved URL, in a new tab; it and the toggle sit above that layer with `relative z-10`. Read links are dimmed and show a "Read" badge.
  - `shared/_toggle_read` is the read/unread button for any `Readable` record (`record:`). It builds its path with `polymorphic_path([ :toggle_read, record ])`; pass `small: true` for the compact card version.
  - `shared/_errors` lists form error messages with no summary heading.
  - External links open with `target="_blank" rel="noopener"`.

## Styling

`app/assets/tailwind/application.css` defines a bookish palette as `@theme` color tokens: `paper`, `page`, `ink`, `muted`, `rule`, `accent`, `accent-deep` and `on-accent`.
- **Dark mode:** each token is `light-dark(light, dark)`, and `:root` has `color-scheme: light dark`. So the OS setting picks the values, and any element can force one with its own `color-scheme` (the reader's Light / Dark). Views never use `dark:` variants.
- **Component classes** (`@apply`): `btn`, `btn-primary`, `btn-danger`, `btn-small`, `label`, `input`, `card`, `link`, `meta`, `badge`, `tab`, `tab-active` and `empty`.
- **Fonts:** the body uses `font-serif`.
- **Class names:** build them from literal strings, never interpolated fragments, so Tailwind's scanner finds them.

## Errors

- `ErrorHandling` (included in `ApplicationController`) rescues:
  - `RecordNotFound`: a bad or missing id redirects home.
  - `RecordNotUnique`: two submits racing past the uniqueness validation redirect back with `duplicate_message`. It defaults to "That book is already in your library."; `LinksController` overrides it until Links is removed.
  - `ParameterMissing`: via `expect_form`, an all-blank form redirects back with "You can't submit an empty form."
  - `InvalidAuthenticityToken`: an expired form redirects home.
- Every handler goes through `respond_with_error(message, status, back:)`. JSON requests get `{ "error": message }` with 404, 409, 400, 422 or 500 respectively; browsers are redirected back (`back: true`) or home.
- A `StandardError` catch-all is registered in production only. On `/` it renders `public/500.html` to avoid a redirect loop.
- Unknown URLs hit the catch-all route `errors#not_found` (JSON gets 404), which is last in the routes and excludes `/rails/*`.
- `config/brakeman.ignore` holds one reviewed false positive: the `link_to @link.url` href, which is safe because of the anchored http/https validation. Its fingerprint changes when that line or `set_link` changes; regenerate it then.

## Authentication

Built from `bin/rails generate authentication` and adapted as in the Posts app:
- The column is `email`, and sign-in uses `User.authenticate_by(email:, password:)`.
- Session helpers are the bang versions, `start_new_session_for!` and `terminate_session!`.
- Sign-in is rate limited to 10 attempts per 3 minutes.
- Every action requires sign-in unless it opts out with `allow_unauthenticated_access`. Only books index (which renders the welcome page when signed out), registrations, sessions new/create and errors not_found opt out.
- There is no password reset: the generator's `PasswordsController`, its views and routes were deleted. Don't re-run the generator; it overwrites `User` and the users migration.

## Specs

- **Conventions:** read `.claude/spec-conventions.md` before writing or changing specs. The `project-spec-writer` skill in `.claude/skills/` does this for you. Both were copied from the Posts app, and rules tagged `[stated]` win over everything except RuboCop.
- **Spec types:** only model specs (`spec/models`) and request specs (`spec/requests`), always with an explicit `type:`.
- **Test data:** no FactoryBot or fixtures. Use `build_user`, `create_user`, `build_book`, `create_book`, `build_link`, `create_link` and `sign_in` from `spec/support/helpers.rb`.
  - `epub_upload(title:, author:, filename:, container:)` builds a tiny EPUB on the fly (`container: false` makes an unreadable one). Each call gets its own `dc:identifier`, so two calls are never duplicates; reuse one upload to make a duplicate. Don't name a `let` `upload`: it would hide the helper's private `upload` method. `pdf_upload` is a non-EPUB. The helper turns off rubyzip's Zip64 headers so Marcel detects the result as `application/epub+zip`.
  - Uploads land in `tmp/storage`, which `rails_helper` deletes after the suite. Jobs use the `:test` adapter, so Active Storage's analyze/purge jobs don't run.
- **Each scenario once, about 1 : 1 with app code** by line count:
  - `spec/requests/access_spec.rb` tests what every page shares, once each: signed out (HTML redirect and JSON 401), someone else's record (HTML not-found redirect and JSON 404), an unknown URL, an empty form, and the duplicate-upload race (the one place a stub is used).
  - Resource specs don't repeat those per action.
  - Validations live in model specs. Each form's request spec has one 422 example.
  - Rules that apply to several fields share an example, and each model has one example proving its DB constraints (NOT NULL, CHECKs, unique indexes) with validations skipped.
  - `errors_on(record, attribute)` in the helpers validates the record and returns that attribute's errors.
- **Coverage:**
  - models: `User` (presence, email uniqueness, name length at 50 and 51, reader settings' defaults, allowed values and size range), `Book` (metadata and its fallbacks, file checks, title and author at 255 and 256, duplicates, `recent` and `filtered`), `Link` (presence, url format and strip, uniqueness, limits, `as_json`), each with its DB constraints;
  - books: the library (cards, a filter tab), the welcome page, `file` (download and 5-minute expiry), the reader page with saved settings, upload, edit, delete, and toggle_read (including a stale tab);
  - users: the account page, `PATCH /user.json` (success ignoring other fields, 422), and account deletion with its books and links;
  - links (to be removed): each outcome once, with JSON only where it differs (list, 201 with `Location`, 422 errors, 204).
- **Not yet covered:** `SessionsController`, and `RegistrationsController` beyond the empty form.
