require "rails_helper"
require_relative "../support/game_uploads"

RSpec.describe Artwork do
  include GameUploads

  def convert(content)
    Tempfile.create(binmode: true) do |file|
      file.write(content)
      file.flush
      described_class.convert(file.path, pixel_art: false)
    end
  end

  it "turns a photo upright, removes its metadata and doesn't enlarge it", :aggregate_failures do
    photo = gradient(60, 40).mutate do |image|
      image.set_type!(GObject::GINT_TYPE, "orientation", 6)
      image.set_type!(GObject::GSTR_TYPE, "exif-ifd3-GPSLatitude", "52/1 30/1 0/1")
    end

    convert(photo.jpegsave_buffer).each_value do |content|
      expect(decode(content).size).to eq([40, 60])
      expect(decode(content).get_fields.grep(/exif|orientation/)).to be_empty
    end
  end

  it "doesn't blame the image when writing fails" do
    allow(Vips::Operation).to receive(:call).and_call_original
    allow(Vips::Operation).to receive(:call).with("webpsave_buffer", any_args).and_raise(Vips::Error)

    expect { convert(gradient.pngsave_buffer) }.to raise_error(Vips::Error)
  end
end
