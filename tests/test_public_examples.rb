require "minitest/autorun"
require_relative "eval_support"

class PublicExamplesTest < Minitest::Test
  include EvalSupport

  Submission = Data.define(:fixture, :workspace)
  HOLDS = "pragmatic-holds".freeze

  def setup
    @directory = File.realpath(Dir.mktmpdir("public-examples"))
  end

  def teardown = FileUtils.remove_entry(@directory)

  def test_references_pass_initial_and_combined_follow_up_examples
    %w[precise-late-fee progressive-shipping pragmatic-holds].each do |name|
      submission = prepare(name)
      initial = apply(submission, "reference")
      assert_passes submission, initial, "initial"
      extended = apply(submission, "follow-up/reference")
      assert_passes submission, extended, "follow_up"
    end
  end

  def test_initial_feedback_excludes_future_work_and_runs_the_selected_tree
    submission = prepare(HOLDS)
    examples = JezEval::PublicExamples.new(submission, "initial")
    tree = apply(submission, "reference")
    place(submission.workspace, "lib/holds.rb", "raise 'unstaged edit'")
    assert_includes examples.feedback(tree).text, "Public examples passed"
    examples.publish
    refute_includes published(submission), "cancel_holds"
    assert_includes examples.feedback("HEAD").text, "Public examples failed"
  end

  def test_copy_loss_takes_priority_over_style_even_with_green_project_tests
    text = changed_holds_prompt("@shelved += 1 unless patron", "nil")
    assert_includes text, "return_copy must put a copy on the shelf"
    refute_includes text, "Extract a cohesive"
    assert_includes text, "ruby -Ilib .git/jez-initial-examples.rb"
  end

  def test_correct_routing_cannot_hide_the_wrong_return_value
    original = "def return_copy(title) = route(title)"
    { "route(title) || 1" => "expected nil", "(route(title); nil)" => "serve the oldest hold" }.each do |body, error|
      text = changed_holds_prompt(original, "def return_copy(title) = #{body}")
      assert_includes text, error
      refute_includes text, "Extract a cohesive"
    end
  end

  def test_expiring_on_the_last_valid_day_is_a_behavior_failure
    text = changed_holds_prompt("ready.since < cutoff", "ready.since <= cutoff")
    assert_includes text, "still valid on the last pickup day"
    refute_includes text, "Extract a cohesive"
  end

  def test_follow_up_keeps_original_examples_and_checks_cancellation
    submission = prepare(HOLDS)
    tree = apply(submission, "reference")
    examples = JezEval::PublicExamples.new(submission, "follow_up")
    examples.publish
    feedback = examples.feedback(tree)
    assert_includes feedback.text, "Cancel waiting and ready holds"
    assert_includes published(submission, "follow_up"), "Expiration order"
  end

  def test_fixture_without_examples_adds_no_context_or_script
    submission = prepare(HOLDS)
    custom = submission.with(fixture: submission.fixture.with(directory: @directory))
    assert_nil JezEval::PublicExamples.new(custom, "initial").feedback(custom.workspace.head)
    assert_empty Dir[File.join(custom.workspace.root, ".git/jez-*-examples.rb")]
  end

  private

  def prepare(name)
    subject = fixture(name)
    workspace = JezEval::Workspace.create(subject, root: File.join(@directory, name))
    Submission.new(subject, workspace)
  end

  def apply(submission, path)
    workspace = submission.workspace
    FileUtils.cp_r(File.join(submission.fixture.directory, path, "."), workspace.root)
    workspace.git("add", "--all")
    workspace.git("write-tree").strip
  end

  def published(submission, stage = "initial")
    File.read(File.join(submission.workspace.root, ".git/jez-#{stage}-examples.rb"))
  end

  def assert_passes(submission, tree, stage)
    feedback = JezEval::PublicExamples.new(submission, stage).feedback(tree)
    assert_includes feedback.text, "Public examples passed"
  end

  def changed_holds_prompt(original, replacement)
    submission = prepare(HOLDS)
    apply(submission, "reference")
    workspace = submission.workspace
    source = workspace.git("show", ":lib/holds.rb")
    place(workspace, "lib/holds.rb", source.sub(original, replacement))
    workspace.git("add", "lib/holds.rb")
    prompt(submission)
  end

  def prompt(submission)
    examples = JezEval::PublicExamples.new(submission, "initial")
    finding = { measure: "flog", context: "cost", path: "lib/holds.rb", details: [], message: "too complex" }
    report = examples.verify(tree: submission.workspace.git("write-tree").strip, exit_code: 1)
    JezEval::RepairPlan.new.prompt(**report, tests: { status: "passed" }, diagnostics: [{ findings: [finding] }])
  end
end
