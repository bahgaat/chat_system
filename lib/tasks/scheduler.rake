namespace :scheduler do
  desc "Start the scheduler to run periodic tasks"
  task start: :environment do
    require "rufus-scheduler"

    scheduler = Rufus::Scheduler.new

    puts "Starting scheduler..."
    puts "Counts update will run every 50 minutes"

    # Schedule counts update every 50 minutes
    scheduler.every "50m" do
      puts "[#{Time.current}] Running counts:update..."
      begin
        Rake::Task["counts:update"].reenable
        Rake::Task["counts:update"].invoke
      rescue StandardError => e
        puts "Error running counts:update: #{e.message}"
        puts e.backtrace
      end
    end

    # Keep the scheduler running
    scheduler.join
  end
end
