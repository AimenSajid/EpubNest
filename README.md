# Reading List

I always have a pile of tabs open for articles I mean to read "later", and later never really comes. This is a small Rails app that fixes that for me. You save a link with a title and an optional note, and once you've read it you tick it off. That's it.

Every reading list is private. You only ever see your own links, and nobody else can open them, even if they guess the URL.

## What it does

- Sign up, sign in and sign out
- Save a link with a title, a URL and an optional note about why you saved it
- Mark a link as read or unread, from the list or from the link's own page
- Filter your list by All, Unread or Read
- Edit or delete links
- Delete your account, which also removes all of your links

Read links fade out a little and get a small "Read" badge, so you can see at a glance what's left. Links open in a new tab, so your list stays where it was.

That's deliberately all there is. No tags, no search, no fetching page titles automatically. I wanted something small that works well rather than something big that half works.

## Built with

- Ruby 4.0.7 and Rails 8.1
- SQLite
- Hotwire (Turbo and Stimulus) with importmap, so there's no Node or JavaScript build step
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

There's no seed data, so you'll start with an empty list.

## Running the tests

```bash
bundle exec rspec
```

There are model specs for `User` and `Link`, and request specs that go through every page the way a browser would. The specs cover:

- validations and database constraints
- the read/unread scopes and filters
- that one user can never see or change another user's links
- sign-in redirects
- error handling (bad ids, unknown pages, empty forms)
- the JSON responses and their status codes

To run everything CI runs (RuboCop, the gem and importmap audits, Brakeman and the specs):

```bash
bin/ci
```

The test style is written down in `.claude/spec-conventions.md`. The short version: no factories or fixtures, just small helpers in `spec/support/helpers.rb`, and no two examples testing the same thing.

## How it's put together

There are three models:

- **User** has a name, an email and a password. It has many links and many sessions.
- **Session** is one row per signed-in browser, and it's what the login cookie points to.
- **Link** has a title, a URL, an optional note and a `read` flag. It belongs to a user.

A few decisions worth knowing about if you're reading the code:

**Rules are enforced in three places.** Every input has a limit in the form (`required`, `maxlength`), a matching validation in the model, and a constraint in the database (`NOT NULL`, `CHECK` lengths, a foreign key and unique indexes). SQLite ignores column length limits, so the lengths are `CHECK` constraints. The limits are:

| Field | Limit |
|---|---|
| Name | 50 characters |
| Email | 255 characters |
| Link title | 255 characters |
| Link URL | 2048 characters, `http://` or `https://` only |
| Link note | 1000 characters, optional |

You also can't save the same URL twice, though two different people can save the same one.

**Privacy comes from scoping, not from checks.** Links are always looked up through `Current.user.links`. If you try to open someone else's link, it simply isn't found, and the app sends you home with a "couldn't find that" message. It doesn't even admit the link exists. The account page lives at `/user` with no id in the URL, so there's no way to reach anyone else's.

**Things that belong together happen together.** Signing up creates the user and their session in one transaction, and deleting an account removes the user, their links and the current session in one. If any step fails, nothing changes.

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

Password reset needs email, and the app doesn't send any, so it isn't there. Editing your account isn't either. The app was also generated without the parts of Rails it doesn't use: no mailers, no background job, cache or cable databases, no file uploads, no rich text, and no Docker or Kamal deploy setup. If any of those become useful later, they can be added back.
