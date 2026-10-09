class AddEpubChecksumToBooks < ActiveRecord::Migration[8.1]
  def change
    add_column :books, :epub_checksum, :string

    # Existing books take the checksum of the file already attached to them.
    reversible do |dir|
      dir.up do
        execute <<~SQL
          UPDATE books SET epub_checksum = (
            SELECT blobs.checksum FROM active_storage_blobs blobs
            JOIN active_storage_attachments attachments ON attachments.blob_id = blobs.id
            WHERE attachments.record_type = 'Book' AND attachments.name = 'epub' AND attachments.record_id = books.id
          )
        SQL
      end
    end

    change_column_null :books, :epub_checksum, false
    add_check_constraint :books, "length(epub_checksum) <= 255", name: "books_epub_checksum_length"
    # One copy of a file per user. Also serves user_id lookups, so the old user_id index goes.
    add_index :books, %i[ user_id epub_checksum ], unique: true
    remove_index :books, :user_id
  end
end
