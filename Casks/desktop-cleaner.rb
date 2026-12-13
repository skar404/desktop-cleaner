cask "desktop-cleaner" do
  version "2026.12.2"
  sha256 "31fef464cf7ee07db9737217a1495e19f259673435bbddae9c99e80100f2228b"

  url "https://github.com/skar404/desktop-cleaner/releases/download/v#{version}/DesktopCleaner-#{version}.zip"
  name "Desktop Cleaner"
  desc "Menu bar app that moves files off the desktop into dated folders"
  homepage "https://github.com/skar404/desktop-cleaner"

  depends_on macos: :sequoia

  app "Desktop Cleaner.app"

  uninstall quit: "malina.mac.clean"

  zap trash: [
    "~/Library/Containers/malina.mac.clean",
  ]
end
