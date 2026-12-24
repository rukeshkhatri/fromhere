# fromhere

**Is this remote job really open to people where you live?**

A lot of "Remote" jobs are only remote inside one country, and you often find out on the last question of the application
form. `fromhere` reads the employer's own post *and* the form's required questions, and tells you before you spend an
evening on it:

```
$ fromhere https://jobs.ashbyhq.com/acme/3f0c… --from Nepal

✗ No · Support Engineer · Acme
  The form asks: “Are you located in either the Americas or Europe?”
  Location: “Remote or In-Office in San Francisco”
  https://jobs.ashbyhq.com/acme/3f0c…
```

It works for any country, needs no account or API key, and quotes the line behind every answer so you can judge for
yourself.

## Install

```
gem install fromhere
```

You need Ruby 3.2 or newer. There are no other dependencies.

## Use

Check a job, several jobs, or a company's whole hiring page:

```
fromhere https://jobs.lever.co/acme/3f0c…
fromhere https://acme.com/careers
```

Links from job boards work too. `fromhere` looks for the employer's own post, even when the board hides the link to it
behind a sign-up. In a test with 70 links (from Jobicy, NoDesk, Remote OK, Remotive and We Work Remotely) it found about
one in three. For the rest it goes by the board's copy, and says so.

Search the open jobs of 217 companies that hire remotely, without the ones that are closed to you:

```
fromhere scan ruby on rails
fromhere scan product designer, ux designer
```

Your country is guessed from your computer's clock. To set it:

```
fromhere scan elixir --from Brazil
export FROMHERE_COUNTRY=Brazil
```

| Option | |
|---|---|
| `-f`, `--from COUNTRY` | where you live |
| `-a`, `--all` | also list the jobs that are closed to you, with the reason |
| `-j`, `--json` | print JSON, for scripts |
| `--fresh` | don't reuse the job lists a scan saved in the last 6 hours |

The exit status is 0 if a job is open to you, 1 if none is, 2 if it's unclear and 3 if something went wrong, so this works:

```
fromhere "$link" && open "$link"
```

## The three answers

- **Yes**: the location, the post or the form lets your country in, and nothing shuts it out.
- **No**: something shuts your country out, or the job is at an office.
- **Maybe**: nothing says where you have to live, or two lines disagree. You see both. Asking the company beats guessing.

The narrowest limit wins. "Remote, Worldwide" with a form that asks "Are you authorized to work in the US?" is a no for
everyone else. Working hours, wishes ("ideally in Berlin") and visa sponsorship never decide anything, but you see them
when they may matter.

## How good is it?

Checked against 52 random remote jobs that played no part in writing the rules, from 37 companies and for people in 15
countries:

| Answer | Jobs | Right |
|---|---|---|
| Yes | 17 | 17 |
| No | 25 | 24 |
| Maybe | 10 | |

The wrong "no" was a company that puts the same US question on the form of every job, even one in Asia. That's a "maybe"
now.

It has limits:

- It only reads English posts. For other languages it says so and goes by the location and the form.
- It can't see what the post and the form don't say. A company can still turn you down for where you live.
- It reads forms on Ashby, BambooHR, Greenhouse, Lever, Recruitee, Rippling and Workable. On SmartRecruiters and other
  sites it reads the post and tells you that it couldn't read the form.
- Pages that only fill in inside a browser can't be read, and some job boards, such as Himalayas, turn programs away. Use
  the employer's own link there.

Got a wrong answer? [Tell me the link and your country](../../issues/new?template=wrong-answer.yml). Most fixes start as
one line in [test/tables](test/tables).

## From Ruby

```ruby
require "fromhere"

verdict = Fromhere.check("https://jobs.lever.co/acme/3f0c…", Fromhere::Country.find("Nepal"))
verdict.answer               # => :no
verdict.reasons.first.quote  # => "You must be based in the United States."
verdict.job.title            # => "Support Engineer"
```

## Privacy

`fromhere` only downloads public job pages, from your computer. It never sends your country or anything else about you,
and it never fills in a form.

## Credits

- City and country names come from [GeoNames](https://www.geonames.org), licensed under
  [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) and cut down to bigger cities. Time zones come from the
  [tz database](https://www.iana.org/time-zones).
- The company list started from [remoteintech/remote-jobs](https://github.com/remoteintech/remote-jobs) and
  [poteto/hiring-without-whiteboards](https://github.com/poteto/hiring-without-whiteboards).

## License

[MIT](LICENSE.txt)
