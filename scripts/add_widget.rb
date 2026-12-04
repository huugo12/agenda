require 'xcodeproj'
proj = Xcodeproj::Project.open('ios/Runner.xcodeproj')
app = proj.targets.find { |t| t.name == 'Runner' }
bundle = app.build_configurations.first.build_settings['PRODUCT_BUNDLE_IDENTIFIER']
ext = proj.new_target(:app_extension, 'AgendaWidget', :ios, '14.0')
group = proj.main_group.new_group('AgendaWidget', 'AgendaWidget')
swift = group.new_file('AgendaWidget.swift')
group.new_file('Info.plist')
ext.add_file_references([swift])
ext.build_configurations.each do |c|
  s = c.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = "#{bundle}.widget"
  s['INFOPLIST_FILE'] = 'AgendaWidget/Info.plist'
  s['PRODUCT_NAME'] = '$(TARGET_NAME)'
  s['SWIFT_VERSION'] = '5.0'
  s['TARGETED_DEVICE_FAMILY'] = '1,2'
  s['SKIP_INSTALL'] = 'YES'
  s['LD_RUNPATH_SEARCH_PATHS'] = '$(inherited) @executable_path/Frameworks @executable_path/../../Frameworks'
end
app.add_dependency(ext)
phase = app.new_copy_files_build_phase('Embed Foundation Extensions')
phase.symbol_dst_subfolder_spec = :plug_ins
bf = phase.add_file_reference(ext.product_reference, true)
bf.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }

phases = app.build_phases
from = phases.index(phase)
to = phases.index { |p| p.isa == 'PBXShellScriptBuildPhase' }
phases.move_from(from, to) if to && from > to

proj.save
puts "Widget añadido: #{bundle}.widget"
