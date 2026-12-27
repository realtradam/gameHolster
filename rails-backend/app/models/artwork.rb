module Artwork
  class RefusedImage < StandardError; end

  UNREADABLE = "can't be read as an image. Use JPEG, PNG, WebP, GIF, AVIF, HEIC or TIFF"
  SMOOTH_SIZE = 1000
  PIXEL_ART_SIZE = 2000

  Vips.cache_set_max(0)

  class << self
    def convert(path, pixel_art:)
      source = Vips::Source.new_from_file(path.to_s)
      return { webp: exact_webp(read(source, PIXEL_ART_SIZE)) } if pixel_art

      image = read(source, SMOOTH_SIZE)
      { avif: avif(image), webp: webp(image) }
    end

    private

    def read(source, size)
      image = Vips::Image.thumbnail_source(source, size, height: size, size: :down, export_profile: "srgb",
                                                         option_string: "fail_on=error").copy_memory
      raise Vips::Error if image.ptr.null?

      image
    rescue Vips::Error
      raise RefusedImage, UNREADABLE
    end

    def avif(image)
      image.heifsave_buffer(Q: 58, compression: :av1, subsample_mode: :off, keep: :none)
    end

    def webp(image)
      image.webpsave_buffer(Q: 80, smart_subsample: true, keep: :none)
    end

    def exact_webp(image)
      image.webpsave_buffer(lossless: true, keep: :none)
    end
  end
end
