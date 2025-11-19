namespace :chat do
  desc "Start the chat creation worker"
  task worker: :environment do
    puts "Starting Chat Creation Worker..."
    ChatCreationWorker.start
  end
end

