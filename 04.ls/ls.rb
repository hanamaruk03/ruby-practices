#!/usr/bin/env ruby
# frozen_string_literal: true

require 'optparse'
require 'pathname'
require 'etc'

COLUMN_SIZE = 3
BYTE_ARRAY = 4
BLOCK_SIZE = 4096
KB_PER_BLOCK = 4

PERMISSION = {
  '000' => '---',
  '001' => '--x',
  '010' => '-w-',
  '011' => '-wx',
  '100' => 'r--',
  '101' => 'r-x',
  '110' => 'rw-',
  '111' => 'rwx'
}.freeze

def main
  options = ARGV.getopts('a', 'r', 'l')
  pathnames = glob_pathnames(options)

  if options['l']
    file_details = build_file_details(pathnames)
    total_blocks = count_total_blocks(file_details)
    puts "total #{total_blocks}"

    print_grid(format_file_details(file_details), ' ')
  else
    entries = pathnames.map { |pathname| pathname.basename.to_s }
    rows = build_horizontal_rows(entries).transpose

    print_grid(rows, '  ')
  end
end

def glob_pathnames(options)
  flags = options['a'] ? File::FNM_DOTMATCH : 0
  pathnames = Pathname.glob('*', flags).sort
  options['r'] ? pathnames.reverse : pathnames
end

def build_file_details(pathnames)
  pathnames.map do |pathname|
    {
      type_and_permission: entry_type(pathname) + change_mode_to_permission(pathname.stat.mode),
      nlink: pathname.stat.nlink,
      owner_name: Etc.getpwuid(pathname.stat.uid).name,
      group_name: Etc.getgrgid(pathname.stat.gid).name,
      size: pathname.size,
      modification_time: pathname.mtime.strftime('%b %d %H:%M'),
      pathname_name: pathname.basename
    }
  end
end

def format_file_details(file_details)
  widths = Hash.new(0)
  file_details.each do |file_detail|
    file_detail.each { |key, value| widths[key] = [widths[key], value.to_s.length].max }
  end
  rjust_symbols = %i[nlink size]
  file_details.map do |file_detail|
    file_detail.map do |key, value|
      rjust_symbols.include?(key) ? value.to_s.rjust(widths[key]) : value.to_s.ljust(widths[key])
    end
  end
end

def count_total_blocks(file_details)
  file_details.sum do |file_detail|
    unit_count = file_detail[:size].ceildiv(BLOCK_SIZE)
    unit_count * KB_PER_BLOCK
  end
end

def change_mode_to_permission(mode)
  mode.to_s(2)[-9..].gsub(/.{1,3}/, PERMISSION)
end

def entry_type(entry)
  if entry.directory?
    'd'
  elsif entry.symlink?
    'l'
  else
    '-'
  end
end

def build_horizontal_rows(entries)
  entries += [nil] while entries.count % COLUMN_SIZE != 0

  row_size = entries.count / COLUMN_SIZE

  entries.each_slice(row_size).filter_map do |row|
    next if row.all?(&:nil?)

    width = row.compact.max_by(&:length).length
    row.map { |f| f&.ljust(width) }
  end
end

def print_grid(rows, separator)
  rows.each do |row|
    puts row.compact.join(separator)
  end
end

main
