# EpubNest

A small Rails app for reading books in the browser. Upload an EPUB and it goes into your library; open it and the reader picks up where you stopped.

Everything is private. You only ever see your own books, and nobody else can open them, even if they guess the URL.

## What it does

- Sign up, sign in and sign out
- Upload an EPUB (up to 50 MB) to your library. The title, author and cover are read from the book, and you can edit the title and author afterwards
- The reader remembers where you stopped. Each book in your library shows how far through it you are, and finishing it marks it read
- Click a book in your library to open it straight in the reader. Mark as read, Edit and Delete are right on its card
- Filter your library by All, Unread or Read
- Read a book in the browser, one page at a time, with Previous / Next buttons, the arrow keys, a swipe on a phone, or the chapter menu. The reader shows which chapter you're in and how far through the book you are
- Bookmark pages inside a book, add a note to each, and jump back to them from the Bookmarks menu. They're listed in reading order with how far through the book each one is, and a removed one can be brought back with Undo
- Pick the reader's font (serif, sans or mono), text size (80–200%), page layout (turn pages, or scroll through each chapter) and theme (light, sepia, dark or follow the system), which covers the whole reader page. Your choices are saved to your account
- Change your password, which signs you out on every other browser
- Delete your account, which also removes all of your books. It asks for your password first

Read books fade out a little and get a small "Read" badge, so you can see at a glance what's left (the Read tab skips both, since every book there is read).

That's deliberately all there is. No tags, no search, no shelves. I wanted something small that works well rather than something big that half works.

## Built with

- Ruby 4.0.10 and Rails 8.1
- SQLite
- Active Storage for uploaded EPUBs, kept on the local disk, and `rubyzip` to read their metadata
- Hotwire (Turbo and Stimulus) with importmap, so there's no Node or JavaScript build step
- [epub.js](https://github.com/futurepress/epub.js) to show the books, with JSZip to unpack them in the browser
- Tailwind CSS v4 through `tailwindcss-rails`
- RSpec for tests
- Rails' built-in authentication generator and `has_secure_password` (bcrypt)

## Getting started

You'll need Ruby 4.0.10 installed. The version is pinned in `.ruby-version`, so rbenv or asdf will pick it up. Cover thumbnails also need libvips (`sudo apt install libvips42t64` on Ubuntu, `brew install vips` on macOS).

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

For design work there's a development-only sample library: `bin/rails design:seed` gives `reader@example.com` (password `design-lab-1234`) 192 public-domain titles from Standard Ebooks in a mix of unread, part-read and read. Each run replaces that user's books. Covers are used when they're in `tmp/design-lab/covers`; without them every book shows the placeholder. The component sheet is at http://localhost:3000/design-lab/components.

## Running the tests

```bash
bundle exec rspec
```

There are model specs for `User`, `Book` and `Bookmark`, and request specs that go through every page the way a browser would. The specs cover:

- validations and database constraints
- reading an EPUB's title and author, and rejecting files that aren't EPUBs, are too big or can't be read
- the read/unread scopes and filters
- that one user can never see, download or change another user's books or bookmarks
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

- **User** has a name, an email and a password. It has many books and sessions.
- **Book** has a title, an optional author, an attached EPUB file and, if the EPUB has one, a cover image. It belongs to a user and has many bookmarks.
- **Bookmark** is a page inside a book: where it is, a label (the chapter and first few words), how far through the book it is and an optional note. It belongs to a book.
- **Session** is one row per signed-in browser, and it's what the login cookie points to.

A few decisions worth knowing about if you're reading the code:

**Rules are enforced in three places.** Every input has a limit in the form (`required`, `maxlength`), a matching validation in the model, and a constraint in the database (`NOT NULL`, `CHECK` lengths, a foreign key and unique indexes). SQLite ignores column length limits, so the lengths are `CHECK` constraints. The limits are:

| Field | Limit |
|---|---|
| Name | 50 characters |
| Email | 255 characters |
| Book title and author | 255 characters each |
| EPUB file | 50 MB, must be a readable EPUB, and not one already in your library |
| Bookmark note | 1000 characters, optional |

You also can't upload the same file twice, though two different people can, and you can't bookmark the same page twice.

**Privacy comes from scoping, not from checks.** Books and bookmarks are always looked up through `Current.user`. If you try to open someone else's, it simply isn't found, and the app sends you home with a "couldn't find that" message. It doesn't even admit it exists. The EPUB file and its cover are private too. `/books/:id/file` checks that the book is yours, then hands you a download link that stops working after 5 minutes, so there's no point sharing it. The account page lives at `/user` with no id in the URL, so there's no way to reach anyone else's.

**Things that belong together happen together.** Signing up creates the user and their session in one transaction, deleting an account removes the user, their books (with their bookmarks) and the current session in one, and changing your password signs out your other browsers in the same transaction. If any step fails, nothing changes.

**Errors don't crash the page.** These all redirect you somewhere sensible with a short message:

- a missing or invalid id
- an unknown URL
- an expired form
- a form submitted completely empty
- a book uploaded twice by double-clicking

In production, anything unexpected is logged and you get a friendly message instead of a stack trace. JSON requests get a status code and `{ "error": "..." }` instead of a redirect.

**Styling is kept in one place.** The colours (parchment, ink and a deep red accent, to go with the reading theme) are defined once as Tailwind theme tokens in `app/assets/tailwind/application.css`. Dark mode just swaps those values when your OS is in dark mode. Repeated pieces like buttons, inputs and cards are small `@apply` classes in the same file.

## Deploying

The app runs on one Oracle Cloud Always Free VM (Ampere A1, Ubuntu). It never sleeps, and its disk keeps the SQLite database and the uploaded books. Caddy serves it over HTTPS at a DuckDNS subdomain, Puma runs under systemd, and UptimeRobot emails you if it stops answering.

### 1. Make sure the account can't cost money

The account is upgraded to **Pay As You Go**, because Oracle can stop an idle Always Free VM on a free account. Always Free resources stay free on Pay As You Go; only resources beyond them are billed. Two safeguards keep it that way:

- **A quota policy** blocks anything billable from being created. In Governance → Quota policies, create one on the root compartment:

  ```
  zero compute-core quotas in tenancy
  zero compute-memory quotas in tenancy
  set compute-core quota standard-a1-core-count to 4 in tenancy
  set compute-core quota standard-a1-core-regional-count to 4 in tenancy
  set compute-memory quota standard-a1-memory-count to 24 in tenancy
  set compute-memory quota standard-a1-memory-regional-count to 24 in tenancy
  set block-storage quota total-storage-gb to 200 in tenancy
  ```

  The first two lines block every VM shape, and the next four allow only the free Ampere allowance (4 cores, 24 GB). Oracle checks Ampere against both a per-domain and a regional count, so both need setting. The last one caps disks at the free 200 GB. Paste it with no blank line at the end, or Oracle reports a syntax error.
- **A budget alert** emails you if anything is charged at all. In Billing → Budgets, create a monthly budget of $1 on the root compartment, with an alert rule on **actual** spend at 10% ($0.10). A budget only warns; the quota policy is what stops charges.

### 2. Create the VM

- Compute → Instances → Create: Ubuntu 24.04, shape `VM.Standard.A1.Flex` with 1 OCPU and 6 GB, the default boot volume, and your SSH key. If it says "out of capacity", try another availability domain or try again later.
- Open ports 80 and 443 in two places:
  - In the subnet's security list, add ingress rules for TCP 80 and 443 from `0.0.0.0/0`.
  - On the VM, open them in `iptables`, since Oracle's Ubuntu image rejects everything else. The rules must sit above the `REJECT` line, so insert them at its number (5 on Ubuntu 24.04):

    ```bash
    sudo iptables -L INPUT --line-numbers
    sudo iptables -I INPUT 5 -m state --state NEW -p tcp --dport 443 -j ACCEPT
    sudo iptables -I INPUT 5 -m state --state NEW -p tcp --dport 80 -j ACCEPT
    sudo netfilter-persistent save
    ```

- At [duckdns.org](https://www.duckdns.org), create a subdomain and set it to the VM's public IP. The IP stays the same when the VM is stopped and started.

### 3. Install the app

```bash
sudo apt update && sudo apt install -y build-essential git sqlite3 libsqlite3-dev libssl-dev libyaml-dev libffi-dev zlib1g-dev rustc fail2ban libvips42t64
git clone https://github.com/rbenv/rbenv.git ~/.rbenv
git clone https://github.com/rbenv/ruby-build.git ~/.rbenv/plugins/ruby-build
echo 'eval "$(~/.rbenv/bin/rbenv init - bash)"' >> ~/.bashrc && source ~/.bashrc
rbenv install 4.0.10 && rbenv global 4.0.10

git clone https://github.com/AimenSajid/EpubNest.git ~/epubnest && cd ~/epubnest
bundle config set --local deployment true
bundle config set --local without "development test"
bundle install
```

`fail2ban` bans addresses that keep failing SSH logins. Copy `config/master.key` from your machine; it's not in git, and `umask 077` makes the file readable only by you from the start:

```bash
ssh ubuntu@<ip> 'umask 077 && cat > ~/epubnest/config/master.key' < config/master.key
```

Then build the CSS, create the database and lock the folder that holds it and the books:

```bash
RAILS_ENV=production bin/rails assets:precompile db:prepare
chmod 700 storage
```

Run Puma under systemd, in `/etc/systemd/system/epubnest.service`:

```ini
[Unit]
Description=EpubNest
After=network.target

[Service]
User=ubuntu
WorkingDirectory=/home/ubuntu/epubnest
Environment=RAILS_ENV=production
Environment=APP_HOST=<name>.duckdns.org
ExecStart=/home/ubuntu/.rbenv/shims/bundle exec puma -C config/puma.rb -b tcp://127.0.0.1:3000
Restart=always

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl enable --now epubnest
```

`APP_HOST` is the only host name the app answers to, so requests with a forged `Host` header are refused. Puma listens on `127.0.0.1` only, so nothing but Caddy can reach it.

### 4. HTTPS with Caddy

Install Caddy from [its apt repository](https://caddyserver.com/docs/install#debian-ubuntu-raspbian), then put this in `/etc/caddy/Caddyfile`:

```
<name>.duckdns.org {
  reverse_proxy 127.0.0.1:3000
}
```

```bash
sudo systemctl reload caddy
```

Caddy gets and renews the certificate by itself. If the first attempt failed (ports still closed), `sudo systemctl restart caddy` retries straight away.

### 5. Health check

At [uptimerobot.com](https://uptimerobot.com) (free plan), add an HTTPS monitor for `https://<name>.duckdns.org/up` every 5 minutes, alerting your email. `/up` answers 200 once the app has booted. If the monitor reports the app is down, check `sudo systemctl status epubnest caddy` or whether the VM is running in the console.

### 6. Nightly backups

`crontab -e`, then add:

```
0 3 * * * cd ~/epubnest && mkdir -p ~/backups && sqlite3 storage/production.sqlite3 ".backup $HOME/backups/db-$(date +\%F).sqlite3" && tar czf ~/backups/files-$(date +\%F).tgz --exclude='*.sqlite3*' storage && find ~/backups -mtime +7 -delete
```

`.backup` copies the database safely while the app is running. Backups older than a week are deleted. They live on the same VM, so download one now and then (`scp -r ubuntu@<ip>:backups .`).

### Updating

```bash
cd ~/epubnest && git pull
bundle install
RAILS_ENV=production bin/rails assets:precompile db:migrate
sudo systemctl restart epubnest
```

## What's not included

Password reset needs email, and the app doesn't send any, so it isn't there. Changing your name or email isn't either. The app was also generated without the parts of Rails it doesn't use: no mailers, no background job, cache or cable databases, no rich text, and no Docker or Kamal deploy setup. If any of those become useful later, they can be added back.
