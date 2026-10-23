# All shared spec helpers live here. Included in every spec by spec/rails_helper.rb.
module SpecHelpers
  PASSWORD = "secret123"
  # The smallest PNG there is: one transparent pixel.
  PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=")

  # Zip64 headers push an EPUB's mimetype entry past where file-type detection looks for it.
  Zip.write_zip64_support = false

  # An unsaved, valid user. Pass only the attributes a test cares about, e.g. build_user(email: nil).
  def build_user(**attributes)
    User.new({ name: "Aimen", email: "user-#{SecureRandom.hex(4)}@example.com", password: PASSWORD }.merge(attributes))
  end

  def create_user(**attributes)
    build_user(**attributes).tap(&:save!)
  end

  # An unsaved book with a generated EPUB attached, owned by an unsaved user unless one is given.
  def build_book(**attributes)
    Book.new({ user: build_user, epub: epub_upload }.merge(attributes))
  end

  def create_book(**attributes)
    build_book(**attributes).tap(&:save!)
  end

  # An unsaved bookmark on a page of a new book unless one is given.
  def build_bookmark(**attributes)
    Bookmark.new({ book: build_book, location: "epubcfi(/6/4!/4/2[#{SecureRandom.hex(4)}])", label: "Chapter 1", progress: 10 }.merge(attributes))
  end

  def create_bookmark(**attributes)
    build_bookmark(**attributes).tap(&:save!)
  end

  # A tiny EPUB built on the fly with only the parts the app reads. Pass container: false for a broken one.
  # Each call is a different file (its own identifier), so one user can have several without them being duplicates.
  # cover: :epub3 marks a cover image in the manifest, :epub2 names it in a meta tag.
  def epub_upload(title: "A Good Book", author: "Jane Writer", filename: "a-good-book.epub", container: true, cover: nil)
    metadata = { identifier: SecureRandom.uuid, title:, creator: author }.compact.map { |field, value| "<dc:#{field}>#{value}</dc:#{field}>" }.join
    metadata += %(<meta name="cover" content="cover"/>) if cover == :epub2
    manifest = %(<manifest><item id="cover" href="images/cover.png" media-type="image/png"#{' properties="cover-image"' if cover == :epub3}/></manifest>) if cover

    upload(filename, "application/epub+zip") do |path|
      Zip::OutputStream.open(path) do |zip|
        # Stored uncompressed and first, where file-type detection looks for it.
        zip.put_next_entry("mimetype", "", nil, Zip::Entry::STORED)
        zip.write "application/epub+zip"
        if container
          zip.put_next_entry("META-INF/container.xml")
          zip.write %(<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OEBPS/content.opf"/></rootfiles></container>)
        end
        zip.put_next_entry("OEBPS/content.opf")
        zip.write %(<package xmlns="http://www.idpf.org/2007/opf"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/">#{metadata}</metadata>#{manifest}</package>)
        if cover
          zip.put_next_entry("OEBPS/images/cover.png")
          zip.write PNG
        end
      end
    end
  end

  def pdf_upload
    upload("notes.pdf", "application/pdf") { |path| File.write(path, "%PDF-1.4\n%%EOF\n") }
  end

  # The record's errors on one attribute after validating it, e.g. errors_on(build_user(name: nil), :name).
  def errors_on(record, attribute)
    record.validate
    record.errors[attribute]
  end

  # Signs in through the real sign-in form, so only works in request specs.
  def sign_in(user)
    post session_path, params: { email: user.email, password: PASSWORD }
  end

  private

  # An uploaded file whose contents the block writes. Rack::Test copies it, so the temp file can go.
  def upload(filename, content_type)
    Tempfile.create([ "upload", File.extname(filename) ]) do |file|
      yield file.path
      Rack::Test::UploadedFile.new(file.path, content_type, original_filename: filename)
    end
  end
end
