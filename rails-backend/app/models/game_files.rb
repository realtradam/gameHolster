require "zip"

module GameFiles
  class RefusedZip < StandardError; end

  INVALID_ZIP = "is not a valid zip file"
  UNSAFE_NAME = "contains an unsafe file name"
  TEMPORARY_PREFIX = "upload-"
  CHUNK_SIZE = 64.kilobytes

  class << self
    def unpack(zip_path)
      delete_abandoned_folders
      folder = root.join("#{TEMPORARY_PREFIX}#{SecureRandom.hex}")
      folder.mkpath
      write_entries(zip_path, folder)
      yield folder
    ensure
      FileUtils.rm_rf(folder) if folder
    end

    def move_into_place(folder, game_id)
      delete(game_id)
      folder.rename(folder_of(game_id))
    end

    def find(game_id, path)
      return if path.split("/").include?("..")

      folder = folder_of(game_id).realpath
      file = File.realpath("#{folder}/#{path}")
      file if file.start_with?("#{folder}/") && File.file?(file)
    rescue SystemCallError, ArgumentError
      nil
    end

    def delete(game_id)
      FileUtils.rm_rf(folder_of(game_id))
    end

    private

    def root
      Rails.configuration.x.game_files_root
    end

    def folder_of(game_id)
      root.join(game_id.to_s)
    end

    def delete_abandoned_folders
      root.glob("#{TEMPORARY_PREFIX}*").each do |folder|
        FileUtils.rm_rf(folder) if folder.mtime < 1.day.ago
      rescue Errno::ENOENT
        next
      end
    end

    def write_entries(zip_path, folder)
      Zip::File.open(zip_path) do |zip|
        raise RefusedZip, INVALID_ZIP unless zip.size == Zip::File.count_entries(zip_path)

        paths = zip.map { |entry| [entry, folder.join(safe_name(entry))] }
        paths.each { |entry, path| write(entry, path) }
      end
    rescue Zip::Error, Zlib::Error
      raise RefusedZip, INVALID_ZIP
    rescue Errno::EEXIST, Errno::ENOTDIR, Errno::ENAMETOOLONG
      raise RefusedZip, UNSAFE_NAME
    end

    def safe_name(entry)
      name = entry.name.dup.force_encoding(Encoding::UTF_8)
      safe = (entry.file? || entry.directory?) && name.valid_encoding? && !name.include?("\0") &&
             !name.start_with?("/") && !name.split("/").include?("..")
      raise RefusedZip, UNSAFE_NAME unless safe

      Pathname(name).cleanpath
    end

    def write(entry, path)
      return path.mkpath if entry.directory?

      path.dirname.mkpath
      checksum = 0
      path.open("wbx") do |file|
        entry.get_input_stream do |input|
          while (chunk = input.read(CHUNK_SIZE))
            file.write(chunk)
            checksum = Zlib.crc32(chunk, checksum)
          end
        end
      end
      raise RefusedZip, INVALID_ZIP unless checksum == entry.crc
    end
  end
end
