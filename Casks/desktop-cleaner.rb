cask "desktop-cleaner" do
  version "2026.12.3"
  sha256 "39ef4f8fe6861977f7c7ddddadc1f0670ec93fe6a2fae16823fb5a08315db4fd"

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
