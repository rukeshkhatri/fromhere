# Contributing

```
bundle install
bundle exec rake
```

That runs the tests and RuboCop. The tests never touch the network.

## Fix a wrong answer

Most rules live in `lib/fromhere/rules`, one file each for the location field, the post, the form and the workplace. Their
tests are plain sentences in `test/tables`:

```
US=yes NP=no | Remote team members must live and work in the United States.
```

Add the sentence that was read wrongly, with the company's name changed to Acme, watch it fail, then fix the rule. When a
sentence can be read two ways, "maybe" is the right answer: a wrong "yes" costs someone an evening.

## Add a company

Add a line to `data/companies.tsv`: the hiring system, the company's name in its address there, and its real name. It
should hire remotely. Then check that it answers:

```
ruby script/check_companies.rb Acme
```

Without a name, the script checks the whole list and prints the companies that are gone.

## Add a hiring system

Write a class like the ones in `lib/fromhere/sources` and add it to the list in `lib/fromhere/source.rb`. The most useful
thing it can do is read the application form.

## Release a version

Change `lib/fromhere/version.rb` and `CHANGELOG.md`, commit, then push a tag:

```
git tag v0.2.0
git push origin main v0.2.0
```

GitHub runs the tests and publishes the gem.
