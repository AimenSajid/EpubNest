# Development only: fills a dev user's library with the sample books in design/samples/books.json, so screens
# can be designed against a real-sized library. Covers come from tmp/design-lab/covers (Standard Ebooks,
# public domain) when present; every 12th book is left without one to show the placeholder.
namespace :design do
  desc "Give reader@example.com (password design-lab-1234) a library of 192 sample books"
  task seed: :environment do
    abort "design:seed runs in development only." unless Rails.env.development?

    # Zip64 headers push the mimetype entry past where file-type detection looks for it.
    Zip.write_zip64_support = false
    # Inline, so Active Storage's analysis (which touches the book) finishes before the dates below are set.
    ActiveJob::Base.queue_adapter = :inline
    user = User.find_or_create_by!(email: "reader@example.com") { |u| u.name = "Aimen Sajid"; u.password = "design-lab-1234" }
    user.books.destroy_all
    covers = Rails.root.join("tmp/design-lab/covers")

    JSON.parse(Rails.root.join("design/samples/books.json").read).each_with_index do |sample, i|
      cover = covers.join("#{i}.jpg")
      cover = nil unless cover.exist? && (i % 12).nonzero?
      epub = Zip::OutputStream.write_buffer(StringIO.new) do |zip|
        zip.put_next_entry("mimetype", "", nil, Zip::Entry::STORED)
        zip.write "application/epub+zip"
        zip.put_next_entry("META-INF/container.xml")
        zip.write %(<container xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="content.opf"/></rootfiles></container>)
        zip.put_next_entry("content.opf")
        zip.write %(<package xmlns="http://www.idpf.org/2007/opf"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier>sample-#{i}</dc:identifier>) +
          %(<dc:title>#{ERB::Util.h(sample["title"])}</dc:title><dc:creator>#{ERB::Util.h(sample["author"])}</dc:creator></metadata>) +
          (cover ? %(<manifest><item id="cover" href="cover.jpg" media-type="image/jpeg" properties="cover-image"/></manifest>) : "") + "</package>"
        if cover
          zip.put_next_entry("cover.jpg")
          zip.write cover.binread
        end
      end
      # Handed over as an upload, like the browser's, since read_metadata reads the uploaded file's path.
      file = Tempfile.new([ "sample-#{i}", ".epub" ], binmode: true).tap { it.write(epub.string); it.rewind }
      book = user.books.create!(epub: ActionDispatch::Http::UploadedFile.new(tempfile: file, filename: "sample-#{i}.epub", type: "application/epub+zip"))

      # A spread of states: not started, part read (the first few most recently), and read.
      progress = [ 0, 34, 0, 100, 61, 0, 8, 100, 0, 77, 0, 23 ][i % 12]
      book.update_columns(location: ("epubcfi(/6/4!/4/2)" if progress.positive?), progress:, read: progress == 100,
        created_at: i.days.ago, updated_at: i.hours.ago)
    end
    puts "#{user.books.count} books for reader@example.com"
  end
end
