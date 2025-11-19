namespace :scheduler do
  desc "Start the scheduler to run periodic tasks"
  task start: :environment do
    require 'rufus-scheduler'

    scheduler = Rufus::Scheduler.new

    puts "Starting scheduler..."
    puts "Counts update will run every 2 minutes"

    # Schedule counts update every 2 minutes
    scheduler.every '2m' do
      puts "[#{Time.current}] Running counts:update..."
      begin
        Rake::Task['counts:update'].reenable
        Rake::Task['counts:update'].invoke
      rescue StandardError => e
        puts "Error running counts:update: #{e.message}"
        puts e.backtrace
      end
    end

    # Keep the scheduler running
    scheduler.join
  end
end

