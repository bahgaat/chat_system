namespace :message do
  desc "Start the message creation worker"
  task worker: :environment do
    puts "Starting Message Creation Worker..."
    MessageCreationWorker.start
  end
end

