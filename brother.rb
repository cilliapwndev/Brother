#!/usr/bin/env ruby

require 'openssl'
require 'discordrb'
require 'rest-client'
require 'json'
require 'date'

# --- 1. SSL BYPASS ---
OpenSSL::SSL::SSLContext::DEFAULT_PARAMS.delete(:verify_flags)
OpenSSL::SSL::SSLContext::DEFAULT_PARAMS[:verify_mode] = OpenSSL::SSL::VERIFY_NONE

# --- 2. CONFIG ---
BOT_TOKEN = 'TOKEN_HERE' 
MY_TEAM_ID = 12345                

bot = Discordrb::Bot.new(token: BOT_TOKEN, intents: :all)

puts "
                      ████████████████                  
                    ████░░░░░░░░░░░░░░████              
                  ██░░░░              ░░░░██            
                ██░░                      ░░██          
              ██░░                          ░░██        
            ██░░                              ░░██      
            ██░░                              ░░██      
          ██░░            ████          ████  ░░░░██    
          ██░░            ████          ████    ░░██    
          ██░░            ████          ████    ░░██    
          ██░░        ░░░░                  ░░░░░░██    
          ██░░        ░░░░        ████      ░░░░░░██    
          ██░░                                  ░░████  
          ██░░                                    ░░░░██
          ██░░                                      ░░██
  ██    ██░░                                    ░░░░░░██
██░░████░░                                    ░░████████
██░░░░░░                                    ░░██        
██░░                                        ░░██        
██░░░░                                    ░░██          
  ████░░                                ░░██            
      ██░░░░                        ░░░░██              
        ████░░░░░░░░░░░░░░░░░░░░░░░░████                
          ██████████████████████████                    

  >> SYSTEM ONLINE. LISTENING ON PORT 443...
"

# --- 3. HELPER FOR IRC TIME ---
def irc_time
  Time.now.strftime('%H:%M')
end

# --- 4. COMMANDS ---

# Trigger: "!roll" (IRC Action Style)
bot.message(content: '!roll') do |event|
  number = rand(1..12)
  # Looks like: [12:00] * Cillia rolls a 5 (d12)
  event.respond "`[#{irc_time}] * #{event.user.name} rolls a #{number} (d12)`"
end

# Trigger: "Ping!" (Simple Chat)
bot.message(content: 'Ping!') do |event|
  event.respond "`[#{irc_time}] <System> Pong! (Latency: #{(Time.now - event.timestamp).to_i * 1000}ms)`"
end

# Trigger: "!upcoming" (Channel Topic Style)
bot.message(content: '!upcoming') do |event|
  # Send a "status" message first
  status_msg = event.respond "`[#{irc_time}] *** Connecting to CTFtime.org...`"

  start_time = Time.now.to_i
  end_time = start_time + (30 * 24 * 60 * 60)

  begin
    # THIS IS THE FIXED URL LINE - DO NOT ADD BRACKETS [] AROUND IT
    url = "https://ctftime.org/api/v1/events/?limit=10&start=#{start_time}&finish=#{end_time}"
    
    response = RestClient.get(url)
    events = JSON.parse(response)
    status_msg.delete

    # Build an IRC-like log inside a code block
    log_output = "```md\n"
    log_output += "[#{irc_time}] *** TOPIC: Upcoming CTF Operations (Next 30 Days)\n"
    log_output += "=============================================================\n"
    
    events.each do |ctf|
      # Format: [2025-01-01] Event Name <URL>
      date = Time.parse(ctf['start']).strftime('%Y-%m-%d')
      log_output += "[#{date}] <#{ctf['title']}>\n"
      log_output += "           └-> #{ctf['url']}\n"
    end
    
    log_output += "```"
    event.respond log_output

  rescue => e
    event.respond "`[#{irc_time}] *** ERROR: Connection reset by peer (#{e.message})`"
  end
end

# Trigger: "!team" (Whois Style)
bot.message(start_with: '!team') do |event|
  parts = event.content.split(' ')
  target_id = parts[1] || MY_TEAM_ID
  
  status_msg = event.respond "`[#{irc_time}] *** WHOIS #{target_id}...`"

  begin
    url = "https://ctftime.org/api/v1/teams/#{target_id}/"
    response = RestClient.get(url)
    data = JSON.parse(response)
    status_msg.delete

    current_year = Time.now.year.to_s
    rating_data = data['rating'][current_year]

    if rating_data
      rank = rating_data['rating_place']
      points = rating_data['rating_points'].round(2)
      score_str = "Rank: ##{rank} | Points: #{points}"
    else
      score_str = "Rank: N/A | Points: 0.0"
    end

    # IRC Whois style output
    event.respond <<~IRC
      ```ini
      [WHOIS RESPONSE]
      User:     #{data['name']}
      Host:     #{data['country']}.ctftime.org
      ID:       #{target_id}
      Channels: ##{current_year}_Ladder
      Status:   #{score_str}
      Link:     [https://ctftime.org/team/#](https://ctftime.org/team/#){target_id}
      ```
    IRC

  rescue RestClient::NotFound
    event.respond "`[#{irc_time}] *** ERROR: No such nick/channel (#{target_id})`"
  rescue => e
    event.respond "`[#{irc_time}] *** ERROR: Socket Error (#{e.message})`"
  end
end

# Trigger: "!scan <country_code>" (e.g., !scan US, !scan RU, !scan PH)
bot.message(start_with: '!scan') do |event|
  input = event.content.split(' ')
  # API expects lowercase country codes (e.g., 'ru', 'us')
  country_code = input[1] ? input[1].downcase : 'us' 
  
  # Thematic "Connecting" message
  status_msg = event.respond "`[#{irc_time}] *** ESTABLISHING SECURE LINK TO REGIONAL NODE [#{country_code.upcase}]...`"

  begin
    # Official API Endpoint
    # Note: This endpoint defaults to the CURRENT year
    url = "https://ctftime.org/api/v1/top-by-country/#{country_code}/"
    
    response = RestClient.get(url, {user_agent: 'DiscordBot (Private/1.0)'})
    data = JSON.parse(response)
    
    status_msg.delete

    if data.empty? || data['2025'].nil? # Adjust year key dynamically if needed
      event.respond "`[#{irc_time}] *** ERROR: No telemetry found for sector [#{country_code.upcase}].`"
    else
      # The API returns a hash where the key is the current year, e.g. { "2025": [ ...teams... ] }
      # We grab the first key (year) to be dynamic
      current_year = data.keys.first
      teams = data[current_year]

      # Build the "Hacker" Interface
      out = "```cpp\n"
      out += "[+] REGIONAL INTELLIGENCE: #{country_code.upcase} (#{current_year})\n"
      out += "========================================================\n"
      out += "RANK | POINTS       | OPERATIVE IDENTIFIER\n"
      out += "-----+--------------+---------------------\n"

      # The API limits to top 10 by default
      teams.each_with_index do |team, index|
        rank = (index + 1).to_s.ljust(4)
        points = team['points'].to_f.round(2).to_s.ljust(12)
        name = team['team_name']
        
        out += "#{rank} | #{points} | #{name}\n"
      end

      out += "\n[!] END OF TRANSMISSION\n"
      out += "```"
      event.respond out
    end

  rescue RestClient::NotFound
    status_msg.delete
    event.respond "`[#{irc_time}] *** 404 ERROR: Sector [#{country_code.upcase}] invalid.`"
  rescue => e
    status_msg.delete
    event.respond "`[#{irc_time}] *** FATAL: Uplink severed (#{e.message})`"
  end
end

# --- 5. START ---
bot.run
