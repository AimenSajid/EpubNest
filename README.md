# Reading List

I always have a pile of tabs open for articles I mean to read "later", and later never really comes. This is a small Rails app that fixes that for me. You save a link with a title and an optional note, and once you've read it you tick it off. It's also becoming a place to read books: upload an EPUB and it goes into your library.

Everything is private. You only ever see your own books and links, and nobody else can open them, even if they guess the URL.

## What it does

- Sign up, sign in and sign out
- Upload an EPUB (up to 50 MB) to your library. The title and author are read from the book, and you can edit them afterwards
- Click a book in your library to open it straight in the reader. Mark as read, Edit and Delete are right on its card
- Filter your library by All, Unread or Read
- Read a book in the browser, one page at a time, with Previous / Next buttons, the arrow keys, or the chapter menu
- Pick the reader's font (serif, sans or mono), text size (80–200%), page layout (turn pages, or scroll through each chapter) and mode (light, dark or follow the system). Your choices are saved to your account
- Save a link with a title, a URL and an optional note about why you saved it
- Mark a link as read or unread, from the list or from the link's own page
- Filter your list by All, Unread or Read
- Edit or delete links
- Delete your account, which also removes all of your books and links

Read links fade out a little and get a small "Read" badge, so you can see at a glance what's left. Links open in a new tab, so your list stays where it was.

That's deliberately all there is. No tags, no search, no fetching page titles automatically. I wanted something small that works well rather than something big that half works.

## Built with

- Ruby 4.0.7 and Rails 8.1
- SQLite
- Active Storage for uploaded EPUBs, kept on the local disk, and `rubyzip` to read their metadata
- Hotwire (Turbo and Stimulus) with importmap, so there's no Node or JavaScript build step
- [epub.js](https://github.com/futurepress/epub.js) to show the books, with JSZip to unpack them in the browser
- Tailwind CSS v4 through `tailwindcss-rails`
- RSpec for tests
- Rails' built-in authentication generator and `has_secure_password` (bcrypt)

## Getting started

You'll need Ruby 4.0.7 installed. The version is pinned in `.ruby-version`, so rbenv or asdf will pick it up.

```bash
git clone <this repo>
cd Capstone
bin/setup --skip-server
```

`bin/setup` installs the gems and creates the database. Then start the app:

```bash
bin/dev
```

This runs the Rails server and the Tailwind watcher together, so CSS changes rebuild as you save. Open http://localhost:3000 and sign up to create your first account. If port 3000 is already taken, `PORT=3001 bin/dev` works too.

There's no seed data, so you'll start with an empty library. Free EPUBs to try are at [Project Gutenberg](https://www.gutenberg.org).

## Running the tests

```bash
bundle exec rspec
```

There are model specs for `User`, `Book` and `Link`, and request specs that go through every page the way a browser would. The specs cover:

- validations and database constraints
- reading an EPUB's title and author, and rejecting files that aren't EPUBs, are too big or can't be read
- the read/unread scopes and filters
- that one user can never see, download or change another user's books or links
- sign-in redirects
- error handling (bad ids, unknown pages, empty forms)
- the JSON responses and their status codes

To run everything CI runs (RuboCop, the gem and importmap audits, Brakeman and the specs):

```bash
bin/ci
```

The test style is written down in `.claude/spec-conventions.md`. The short version: no factories or fixtures, just small helpers in `spec/support/helpers.rb`, and no two examples testing the same thing.

## How it's put together

There are four models:

- **User** has a name, an email and a password. It has many books, links and sessions.
- **Book** has a title, an optional author and an attached EPUB file. It belongs to a user.
- **Session** is one row per signed-in browser, and it's what the login cookie points to.
- **Link** has a title, a URL, an optional note and a `read` flag. It belongs to a user.

A few decisions worth knowing about if you're reading the code:

**Rules are enforced in three places.** Every input has a limit in the form (`required`, `maxlength`), a matching validation in the model, and a constraint in the database (`NOT NULL`, `CHECK` lengths, a foreign key and unique indexes). SQLite ignores column length limits, so the lengths are `CHECK` constraints. The limits are:

| Field | Limit |
|---|---|
| Name | 50 characters |
| Email | 255 characters |
| Book title and author | 255 characters each |
| EPUB file | 50 MB, must be a readable EPUB, and not one already in your library |
| Link title | 255 characters |
| Link URL | 2048 characters, `http://` or `https://` only |
| Link note | 1000 characters, optional |

You also can't save the same URL twice, though two different people can save the same one.

**Privacy comes from scoping, not from checks.** Books and links are always looked up through `Current.user`. If you try to open someone else's, it simply isn't found, and the app sends you home with a "couldn't find that" message. It doesn't even admit it exists. The EPUB file is private too. `/books/:id/file` checks that the book is yours, then hands you a download link that stops working after 5 minutes, so there's no point sharing it. The account page lives at `/user` with no id in the URL, so there's no way to reach anyone else's.

**Things that belong together happen together.** Signing up creates the user and their session in one transaction, and deleting an account removes the user, their books, their links and the current session in one. If any step fails, nothing changes.

**Errors don't crash the page.** These all redirect you somewhere sensible with a short message:

- a missing or invalid id
- an unknown URL
- an expired form
- a form submitted completely empty
- a link saved twice by double-clicking

In production, anything unexpected is logged and you get a friendly message instead of a stack trace. JSON requests get a status code and `{ "error": "..." }` instead of a redirect.

**Styling is kept in one place.** The colours (parchment, ink and a deep red accent, to go with the reading theme) are defined once as Tailwind theme tokens in `app/assets/tailwind/application.css`. Dark mode just swaps those values when your OS is in dark mode. Repeated pieces like buttons, inputs and cards are small `@apply` classes in the same file.

## JSON

Every link URL also answers in JSON: add `.json` to it. A link looks like this:

```json
{ "id": 5, "title": "Rails guide", "url": "https://guides.rubyonrails.org",
  "note": null, "read": false, "host": "guides.rubyonrails.org",
  "created_at": "2026-10-06T13:20:00Z", "updated_at": "2026-10-06T13:20:00Z" }
```

| Request | Success | Failure |
|---|---|---|
| `GET /links.json` (`?filter=unread` or `read` works too) | 200 and a list | 401 signed out |
| `GET /links/:id.json` | 200 and the link | 404, 401 |
| `POST /links.json` | 201 and the link | 422 and the errors, 400 empty, 409 duplicate, 401 |
| `PATCH /links/:id.json` | 200 and the link | 422 and the errors, 404, 401 |
| `DELETE /links/:id.json` | 204, no body | 422, 404, 401 |
| `PATCH /links/:id/toggle_read.json` with `{ "read": true }` or `false` | 200 and the link | 422, 404, 401 |

Someone else's link answers 404, just like a missing one. Sign-in is still the browser cookie, so the easiest way to look is to sign in and open http://localhost:3000/links.json. From the terminal, copy the `session_id` cookie out of your browser:

```bash
curl -b "session_id=<cookie value>" http://localhost:3000/links.json
curl -b "session_id=<cookie value>" "http://localhost:3000/links.json?filter=unread"
```

Creating, changing and deleting also need the page's CSRF token, so they're meant for JavaScript running on the app's own pages:

```js
fetch("/links.json", {
  method: "POST",
  headers: { "Content-Type": "application/json",
             "X-CSRF-Token": document.querySelector("meta[name=csrf-token]").content },
  body: JSON.stringify({ link: { title: "Rails guide", url: "https://guides.rubyonrails.org" } })
})
```

There are no API tokens for outside programs.

## What's not included

Password reset needs email, and the app doesn't send any, so it isn't there. Editing your account isn't either. The app was also generated without the parts of Rails it doesn't use: no mailers, no background job, cache or cable databases, no rich text, and no Docker or Kamal deploy setup. If any of those become useful later, they can be added back.
