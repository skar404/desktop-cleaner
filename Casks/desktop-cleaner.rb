cask "desktop-cleaner" do
  version "2026.12.1"
  sha256 "6872398388044d5a4e191344d46df69f10631879a3fc125c8a8f9a6641fa3d0f"

  url "https://github.com/skar404/desktop-cleaner/releases/download/v#{version}/DesktopCleaner-#{version}.zip"
  name "Desktop Cleaner"
  desc "Menu bar app that moves files off the desktop into dated folders"
  homepage "https://github.com/skar404/desktop-cleaner"

  depends_on macos: :sequoia

  app "clean.app"

  uninstall quit: "malina.mac.clean"

  zap trash: [
    "~/Library/Containers/malina.mac.clean",
  ]
end
