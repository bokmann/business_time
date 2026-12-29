require 'helper'

describe "calculating business duration" do
  it "properly calculate business duration" do
    monday = Date.parse("December 20, 2010")
    wednesday = Date.parse("December 22, 2010")
    assert_equal 2, monday.business_days_until(wednesday)
  end

  it "can calculate exclusive business duration" do
    monday = Date.parse("December 20, 2010")
    wednesday = Date.parse("December 22, 2010")
    assert_equal 2, monday.business_days_until(wednesday, false)
  end

  it "can calculate inclusive business duration" do
    monday = Date.parse("December 20, 2010")
    wednesday = Date.parse("December 22, 2010")
    assert_equal 3, monday.business_days_until(wednesday, true)
  end

  it "can calculate inclusive business duration over weekends" do
    sunday = Date.parse("November 15, 2015")
    friday = Date.parse("November 20, 2015")
    assert_equal 5, sunday.business_days_until(friday, true)
  end

  it "can calculate inclusive business duration with holidays passed as options" do
    monday = Date.parse("June 20, 2022")
    friday = Date.parse("June 24, 2022")
    tuesday_holiday = Date.parse("June 22, 2022")
    assert_equal 4, monday.business_days_until(friday, inclusive=true, holidays: [tuesday_holiday])
  end

  it "counts the same business hours for Time and DateTime across a holiday" do
    BusinessTime::Config.beginning_of_workday = "09:00"
    BusinessTime::Config.end_of_workday = "18:00"
    BusinessTime::Config.holidays << Date.new(2017, 10, 18)
    monday = Time.new(2017, 10, 16, 0, 0, 0, "+03:00")
    friday = Time.new(2017, 10, 20, 0, 0, 0, "+03:00")

    assert_equal 27.hours, monday.business_time_until(friday)
    assert_equal 27.hours, monday.to_datetime.business_time_until(friday.to_datetime)
  end

  it "counts partial DateTime workdays in seconds in either direction" do
    monday = DateTime.new(2017, 10, 16, 15, 30)
    tuesday = DateTime.new(2017, 10, 17, 10, 15)

    assert_equal 30.minutes, monday.business_time_until(DateTime.new(2017, 10, 16, 16))
    assert_equal 165.minutes, monday.business_time_until(tuesday)
    assert_equal(-165.minutes, tuesday.business_time_until(monday))
  end

  it "includes the final second of a DateTime workday ending at midnight" do
    BusinessTime::Config.work_hours = { mon: ["00:00", "00:00"], tue: ["00:00", "00:00"] }
    monday = DateTime.new(2017, 10, 16, 23, 59, 58)
    tuesday = DateTime.new(2017, 10, 17, 0, 0, 1)

    assert_equal 3, monday.business_time_until(tuesday)
  end

  it "preserves whole seconds across midnight when the milliseconds match" do
    BusinessTime::Config.work_hours = { mon: ["00:00", "00:00"], tue: ["00:00", "00:00"] }
    monday = Time.utc(2017, 10, 16, 23, 59, 58, 3_000)
    tuesday = Time.utc(2017, 10, 17, 0, 0, 0, 3_000)

    [
      [monday, tuesday],
      [monday.to_datetime, tuesday.to_datetime],
      [monday.in_time_zone("UTC"), tuesday.in_time_zone("UTC")]
    ].each do |from, to|
      assert_equal 2, from.business_time_until(to)
      assert_equal(-2, to.business_time_until(from))
    end
  end

  it "properly calculate business time with respect to work_hours" do
    friday = Time.parse("December 24, 2010 15:00")
    monday = Time.parse("December 27, 2010 11:00")
    BusinessTime::Config.work_hours = {
        :mon => ["9:00", "17:00"],
        :fri => ["9:00", "17:00"],
        :sat => ["10:00", "15:00"]
    }
    assert_equal 9.hours, friday.business_time_until(monday)
  end

  it "properly calculate business time with respect to work_hours with UTC time zone" do
    Time.zone = 'UTC'

    monday = Time.zone.parse("May 28 11:04:26 +0300 2012")
    tuesday = Time.zone.parse("May 29 17:56:45 +0300 2012")
    BusinessTime::Config.work_hours = {
        :mon => ["9:00", "18:00"],
        :tue => ["9:00", "18:00"],
        :wed => ["9:00", "18:00"]
    }
    assert_equal 53805.0, monday.business_time_until(tuesday)
    Time.zone = nil
  end

  it "properly calculate business time with respect to work_hours some 00:24 days" do
    friday = Time.parse("December 24, 2010 15:00")
    monday = Time.parse("December 27, 2010 11:00")
    BusinessTime::Config.work_hours = {
        :mon => ["0:00", "0:00"],
        :fri => ["0:00", "0:00"],
        :sat => ["11:00", "15:00"]
    }
    assert_equal 24.hours, friday.business_time_until(monday)
  end

  it "properly calculate business time with respect to work_hours with all days as 00:24" do
    friday = Time.parse("December 24, 2010 15:00")
    monday = Time.parse("December 27, 2010 11:00")
    BusinessTime::Config.work_hours = {
        :mon => ["00:00", "00:00"],
        :fri => ["00:00", "00:00"],
        :sat => ["00:00", "00:00"],
        :sun => ["00:00", "00:00"]
    }
    assert_equal 68.hours, friday.business_time_until(monday)
  end

  it 'properly calculate overnight business time' do
    BusinessTime::Config.work_hours = {
        mon: ["08:00", "20:00"],
        tue: ["08:00", "20:00"],
    }
    BusinessTime::Config.holidays = []

    created_at = Time.local(2014, 05, 12, 20, 50) #yesterday night 20:50
    published_at = Time.local(2014, 05, 13, 8, 10) #today morning 08:10
    assert created_at.monday?
    assert published_at.tuesday?

    assert_equal 10.minutes, created_at.business_time_until(published_at)
  end
end
