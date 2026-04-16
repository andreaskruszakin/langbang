#!/usr/bin/env ruby
# Adds the TunnelVisionNotificationService target (Notification Service Extension)
# to the TunnelVision.xcodeproj. Idempotent — safe to re-run.
#
# Usage: ruby scripts/add_notification_service_extension.rb

require 'rubygems'
gem 'xcodeproj'
require 'xcodeproj'

PROJECT_PATH = File.expand_path('../TunnelVision.xcodeproj', __dir__)
TARGET_NAME = 'TunnelVisionNotificationService'
BUNDLE_ID = 'com.davidpukha.TunnelVision.TunnelVisionNotificationService'
TEAM_ID = '65FW8ZLXPG'
DEPLOYMENT_TARGET = '18.4'
FOLDER = TARGET_NAME  # TunnelVisionNotificationService/

project = Xcodeproj::Project.open(PROJECT_PATH)

# Idempotent: bail if target already exists.
if project.targets.any? { |t| t.name == TARGET_NAME }
  puts "⏭  Target #{TARGET_NAME} already exists — nothing to do."
  exit 0
end

app_target = project.targets.find { |t| t.name == 'TunnelVision' } or abort('Main app target not found')
monitor_target = project.targets.find { |t| t.name == 'TunnelVisionMonitor' } or abort('TunnelVisionMonitor not found')

# --- 1. Create the new target ---
nse_target = project.new_target(
  :app_extension,
  TARGET_NAME,
  :ios,
  DEPLOYMENT_TARGET,
  project.products_group,
  :swift
)

# --- 2. Align build settings with TunnelVisionMonitor ---
nse_target.build_configurations.each do |config|
  bs = config.build_settings
  bs['PRODUCT_NAME'] = '$(TARGET_NAME)'
  bs['PRODUCT_BUNDLE_IDENTIFIER'] = BUNDLE_ID
  bs['DEVELOPMENT_TEAM'] = TEAM_ID
  bs['CODE_SIGN_STYLE'] = 'Automatic'
  bs['CODE_SIGN_ENTITLEMENTS'] = "#{FOLDER}/#{TARGET_NAME}.entitlements"
  bs['INFOPLIST_FILE'] = "#{FOLDER}/Info.plist"
  bs['IPHONEOS_DEPLOYMENT_TARGET'] = DEPLOYMENT_TARGET
  bs['SWIFT_VERSION'] = '5.0'
  bs['TARGETED_DEVICE_FAMILY'] = '1,2'
  bs['SKIP_INSTALL'] = 'YES'
  bs['LD_RUNPATH_SEARCH_PATHS'] = '$(inherited) @executable_path/Frameworks @executable_path/../../Frameworks'
  bs['GENERATE_INFOPLIST_FILE'] = 'YES'                  # Xcode auto-synthesizes CFBundleIdentifier etc. and merges with INFOPLIST_FILE
  bs['INFOPLIST_KEY_CFBundleDisplayName'] = TARGET_NAME
  bs['INFOPLIST_KEY_NSHumanReadableCopyright'] = ''
  bs['CURRENT_PROJECT_VERSION'] = '2'                    # must match parent app — align when bumping
  bs['MARKETING_VERSION'] = '1.3.8'                      # must match parent app — align when bumping
end

# --- 3. Wire source files ---
group = project.main_group.find_subpath(FOLDER, true)
group.set_source_tree('SOURCE_ROOT')
group.set_path(FOLDER)

source_files = %w[
  NotificationService.swift
  ApprovalPayload.swift
  BlockingSharedTypes.swift
  ShieldUnlockApplier.swift
]
source_files.each do |name|
  next if group.files.any? { |f| f.path == name }
  file_ref = group.new_file(name)
  nse_target.source_build_phase.add_file_reference(file_ref, true)
end

# Info.plist and entitlements — file reference only, not compiled.
%w[Info.plist TunnelVisionNotificationService.entitlements].each do |name|
  next if group.files.any? { |f| f.path == name }
  group.new_file(name)
end

# --- 4. Embed the extension in the main app ---
embed_phase = app_target.copy_files_build_phases.find { |p| p.symbol_dst_subfolder_spec == :plug_ins || p.name == 'Embed Foundation Extensions' || p.name == 'Embed App Extensions' }
embed_phase ||= app_target.new_copy_files_build_phase('Embed Foundation Extensions').tap do |phase|
  phase.symbol_dst_subfolder_spec = :plug_ins
end
unless embed_phase.files.any? { |f| f.display_name == "#{TARGET_NAME}.appex" }
  ref = embed_phase.add_file_reference(nse_target.product_reference, true)
  ref.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
end

# --- 5. App -> NSE dependency ---
unless app_target.dependencies.any? { |d| d.target == nse_target }
  app_target.add_dependency(nse_target)
end

# --- 6. Save ---
project.save
puts "✅ Added #{TARGET_NAME} target."
puts "   Bundle ID: #{BUNDLE_ID}"
puts "   Team: #{TEAM_ID}"
puts "   Files: #{source_files.join(', ')}"
