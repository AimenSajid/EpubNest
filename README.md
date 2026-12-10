# EpubNest

A small, private library and reader for your own EPUBs. Upload a book and it goes into your library; open it and the reader picks up where you stopped, on a laptop or a phone.

**Try it:** https://epubnest.duckdns.org

Your library is yours alone. You only ever see your own books, and nobody else can open them, even if they guess the link.

## What you can do

- Upload an EPUB (up to 50 MB) and its title, author and cover are filled in from the book. You can fix the title or author afterwards if they're off
- Open your library and the books you're partway through are waiting at the top under **Continue reading**, with the rest as a grid of covers, each with a little progress bar
- Switch between All, Unread and Read
- Click a cover to start reading. Marking it read, editing or deleting it lives in the book's Options menu
- Turn pages with Previous / Next, the arrow keys, a swipe on your phone, or jump straight to a chapter. You can always see which chapter you're in and how far along you are
- Close the book whenever you like. It reopens on the same page, and reaching the end marks it read
- Bookmark a page, jot a note on it, and come back to it from the Bookmarks menu. If you remove one by mistake, Undo brings it back
- Change the font (serif, sans or mono), the text size from 80% to 200%, pages or scrolling, and the theme (light, sepia, dark or system). Your choices are saved to your account
- Change your password, which signs you out everywhere else, or delete your account and all your books

## Built with

- Ruby 4.0 and Rails 8.1
- SQLite
- Active Storage for the books and covers, `rubyzip` to read a book's details, and `image_processing` (libvips) to make cover thumbnails
- Hotwire (Turbo and Stimulus) with importmap, so there's no Node or JavaScript build step
- [epub.js](https://github.com/futurepress/epub.js) to display the books, with [JSZip](https://stuk.github.io/jszip/) to unpack them in the browser
- Tailwind CSS v4 through `tailwindcss-rails`
- Rails' authentication generator with `has_secure_password` (bcrypt)
- RSpec, RuboCop (`rubocop-rails-omakase`), Brakeman and bundler-audit
- Hosted on an Oracle Cloud VM, with Puma behind Caddy for HTTPS

## Running it yourself

The app needs Ruby 4.0.10 (it's pinned in `.ruby-version`, so rbenv or asdf will pick it up) and libvips for the cover thumbnails (`sudo apt install libvips42t64` on Ubuntu, `brew install vips` on macOS).

```bash
git clone https://github.com/AimenSajid/EpubNest.git
cd EpubNest
bin/setup --skip-server
bin/dev
```

`bin/setup` installs the gems and creates the database, and `bin/dev` starts the Rails server alongside the Tailwind watcher. Then open http://localhost:3000 and sign up. If port 3000 is busy, `PORT=3001 bin/dev` works too.

It starts with an empty library. [Project Gutenberg](https://www.gutenberg.org) and [Standard Ebooks](https://standardebooks.org) have plenty of free EPUBs to try.

## Tests

```bash
bundle exec rspec   # the specs
bin/ci              # RuboCop, the gem and importmap audits, Brakeman and the specs
```

There are model specs for `User`, `Book` and `Bookmark`, and request specs that use every page the way a browser would. Between them they check:

- every validation, and the database constraints behind it
- reading a book's title, author and cover, and turning away files that aren't EPUBs, are too big or can't be read
- the library's filters, progress and covers
- signing up, in and out, changing your password and deleting your account
- that nobody can see, download or change someone else's books or bookmarks
- what happens with bad ids, unknown pages, empty forms and double submits
- the reader's saves and the responses it gets back

The testing style is written down in `.claude/spec-conventions.md`. In short: no factories or fixtures, a few small helpers in `spec/support/helpers.rb`, and each scenario tested once.

## How it works

There are four models:

- **User**: a name, an email, a password and your reading settings. It has many books and sessions.
- **Book**: a title, an optional author, the EPUB itself and its cover, if it has one. It remembers where you stopped and how far through you are, and has many bookmarks.
- **Bookmark**: a page inside a book, with a label (the chapter and its first few words), how far through the book it is, and an optional note.
- **Session**: one per signed-in browser. It's what your login cookie points to.

A few choices worth knowing about if you're reading the code:

### Validation

Each input is limited in the form (`required`, `maxlength`), validated in the model, and constrained in the database (`NOT NULL`, `CHECK` lengths, foreign keys and unique indexes). SQLite ignores column length limits, so the lengths are `CHECK` constraints.

| Field | Limit |
|---|---|
| Name | 50 characters |
| Email | 255 characters |
| Book title and author | 255 characters each |
| EPUB file | 50 MB, a readable EPUB, and not one already in your library |
| Bookmark note | 1000 characters, optional |

### Privacy

Books and bookmarks are always looked up through the signed-in user, so someone else's record isn't found and the app doesn't reveal that it exists. Books and covers are handed out only after checking they're yours, through a link that stops working after 5 minutes. Your account page is just `/user`, with no id to swap out.

### Transactions

Signing up creates your account and signs you in as one step. Deleting your account removes it, your books, your bookmarks and your session all at once. Changing your password and signing out your other browsers is one step too. If any part fails, nothing changes.

### Errors

A wrong link, an expired form, an empty form or a double-clicked upload takes you somewhere sensible with a short message. In production, anything unexpected shows a short "Something went wrong" message instead of an error page, and the error is written to the app's log with its backtrace. On the server, `journalctl -u epubnest | grep -A 20 "Unexpected error"` shows them. For an email or a dashboard of errors instead, [Sentry](https://sentry.io) can be added.

### Security

A Content Security Policy only allows the app's own scripts, sign-in and other password checks are rate limited, and Brakeman and bundler-audit run on every change.

## Credits

- [epub.js](https://github.com/futurepress/epub.js) (BSD 2-Clause) and [JSZip](https://stuk.github.io/jszip/) (MIT or GPLv3), in `vendor/javascript`
- [Lora](https://github.com/cyrealtype/Lora-Cyrillic) and [Figtree](https://github.com/erikdkennedy/figtree) fonts (SIL Open Font License 1.1), in `app/assets/fonts`

## License

[MIT](LICENSE) © 2026 Aimen Sajid
