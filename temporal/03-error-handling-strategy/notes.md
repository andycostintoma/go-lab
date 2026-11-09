# Crafting an Error Handling Strategy with Go

## Table of Contents

- [Welcome](#welcome)
  - [Prerequisites](#prerequisites)
  - [Example Code and Learning Approach](#example-code-and-learning-approach)
  - [Course Goals](#course-goals)
- [Course Outcomes](#course-outcomes)
  - [Recommend an Error Handling Strategy](#recommend-an-error-handling-strategy)
  - [Implement an Error Handling Strategy](#implement-an-error-handling-strategy)
  - [Integrate Appropriate Error Handling Mechanisms](#integrate-appropriate-error-handling-mechanisms)
- [Platform vs. Application Failures](#platform-vs-application-failures)
  - [Failures and Errors](#failures-and-errors)
  - [Platform Failures](#platform-failures)
  - [Application Failures](#application-failures)
  - [Backward and Forward Recovery](#backward-and-forward-recovery)
- [The Temporal Error Model](#the-temporal-error-model)
  - [Errors Across Process and Language Boundaries](#errors-across-process-and-language-boundaries)
  - [The Failure Protobuf](#the-failure-protobuf)
  - [Demo: Python Activity, Java Workflow, Go Client](#demo-python-activity-java-workflow-go-client)
  - [Inspecting the Failure Chain](#inspecting-the-failure-chain)
  - [Running the Error Propagation Demo](#running-the-error-propagation-demo)
  - [Observing the Results](#observing-the-results)
  - [Error Propagation Demo Commands](#error-propagation-demo-commands)

## Welcome

### Prerequisites

This course is intended for experienced software developers with **basic Go proficiency** and a foundational understanding of Temporal. You should already be able to:

- Develop and execute Temporal Workflows and Activities in Go.
- Navigate the Temporal Web UI.
- Configure and run a Worker.
- Explain the high-level interactions between a Temporal application and the Temporal Service during Workflow Execution.

The recommended prerequisites are **Introducing the Temporal Platform** (`01-temporal-101/`) and **Exploring Durable Execution** (`02-exploring-durable-execution/`). Expert Go knowledge is not required. If you have already completed those courses, there is no need to review them first: this course recaps relevant material.

### Example Code and Learning Approach

The examples build on Exploring Durable Execution and reuse familiar business logic, including the **Pizza Delivery Workflow**.

The example code teaches specific Temporal concepts; it is **not a ready-to-use production template**.

### Course Goals

The course focuses on designing and implementing **error handling strategies that map business logic to Temporal's execution model**. It covers:

- The nature of different types of failures.
- Temporal's support for addressing those failures.
- **Idempotence**, **Heartbeating**, and the **Saga Pattern** as techniques for maintaining application correctness and responsiveness.

## Course Outcomes

The course develops three groups of skills for mapping business error handling requirements to Temporal. **Idempotence, sagas, and Heartbeating** support application correctness and responsiveness throughout.

### Recommend an Error Handling Strategy

- Explain how Temporal represents errors.
- Compare **platform errors** with **application errors**.
- Explain the differences between **timeouts** and **failures**.
- Determine when it is appropriate to fail a **Workflow Execution**.
- Determine when it is appropriate to fail an **Activity Execution**.

### Implement an Error Handling Strategy

- Explain how Temporal handles retries.
- Apply a custom **Retry Policy** to Workflow and Activity Execution.
- Customize the Retry Policy for a specific Activity execution.
- Determine whether an error should be **retried** or treated as **non-retryable**.
- Define specific error types as non-retryable.

### Integrate Appropriate Error Handling Mechanisms

- Implement **Activity Heartbeating** to detect failure in a long-running Activity.
- Track Activity Execution progress using **Heartbeat messages**.
- Use **Termination** and **Cancellation** to end a Workflow Execution.

## Platform vs. Application Failures

Temporal Workflows coordinate processes such as money transfers, e-commerce orders, and infrastructure provisioning. **Durable Execution** preserves progress through infrastructure failures so execution can resume. It does not guarantee that every business operation succeeds: application logic still determines whether the process completes successfully or ends in failure.

As a Temporal developer, you map business logic to **Workflows and Activities** and define:

- What failure means for the business process.
- How to detect it.
- How to recover from it or end the process appropriately.

![Two applications built on a shared platform layer](figures/platform-vs-application-layer.png)

The platform provides shared recovery mechanisms beneath the applications. Each application supplies the domain-specific decisions the platform cannot make.

### Failures and Errors

Although the terms are sometimes used interchangeably, they describe different things:

| Term | Meaning | Example |
| :--- | :--- | :--- |
| **Failure** | Unwanted behavior or a condition that can affect the application. | A network outage prevents a microservice request from succeeding. |
| **Error** | The representation used to communicate that failure to the invoking code. | The request returns a Go `error`. |

Temporal SDKs follow their language's conventions. What one SDK calls a **Failure** or **Exception** may be called an **Error** in another. This course uses Go's error terminology.

Failures can be classified as **platform-level** or **application-level**, according to the layer capable of detecting and mitigating them. The important question is whether recovery requires knowledge of the application's business rules.

### Platform Failures

Platform failures arise from servers, networks, or other environmental conditions outside the Workflow's business logic. They can often be mitigated through retries without domain-specific decisions.

For example, a temporary network outage prevents an Activity from calling a microservice. Retrying the request after connectivity returns can allow the Workflow to continue without changing its business logic.

When the platform handles a failure successfully, its recovery is **transparent to application logic**. Similarly, the operating system's networking stack can reorder packets without requiring a web browser to implement that recovery itself.

Retries do not guarantee that an outage will resolve. If recovery requires a business decision—such as abandoning an order after its delivery deadline—the application must handle that outcome.

### Application Failures

Application failures are detected by user code and require application-specific handling. Examples include invalid form data or a rejected payment. They can represent an expected business rejection, not necessarily a programming bug.

**Retrying unchanged input usually does not resolve these failures.** Recovery may require different data, a code fix, or external intervention.

For example, charging an **expired credit card** repeatedly will still fail. Business logic must decide what happens next, such as:

1. Cancel the order.
2. Display an error message to the customer.
3. Return reserved items to inventory.

The platform cannot infer these decisions from the payment failure alone.

### Backward and Forward Recovery

| Recovery approach | What happens | Typical use |
| :--- | :--- | :--- |
| **Forward recovery** | Retry the failed operation, then continue from the point of failure without undoing previous work. | Platform failures such as a temporary network outage. |
| **Backward recovery** | Undo or compensate for earlier work to return to an acceptable prior business state. | Application failures such as canceling an order and releasing inventory after payment is rejected. |

These are typical strategies, not rigid rules: choose recovery based on the business outcome required. Backward recovery across external systems generally uses **compensating operations**, rather than assuming a database-style rollback can erase every completed side effect. This is the role of the **Saga Pattern**, covered later in the course.

## The Temporal Error Model

### Errors Across Process and Language Boundaries

Temporal execution is not an ordinary local call stack. A client starts a Workflow, and the Workflow schedules Activities that may run in different processes and languages. Errors must cross those boundaries before the invoking code can handle them.

Each SDK uses its language's native error handling, while Temporal converts failures to a **language-neutral representation** for transport and persistence. For example, a Java Activity's exception can be surfaced to a Python Workflow through the Python SDK's error model; the Python process does not receive a live Java exception object.

**Not every failed task immediately produces a catchable error in Workflow code.** Retryable Activity failures are retried according to policy while the Activity Future remains pending. The eventual unsuccessful outcome is surfaced to the Workflow when retries stop. Workflow Task failures are also distinct from a failed Workflow Execution: a task-level problem can leave the execution open and unable to progress.

### The Failure Protobuf

Temporal's service APIs use **gRPC** and **Protocol Buffers (protobufs)**. Protobufs define structured messages that can be serialized and exchanged between processes. Temporal's `Failure` message preserves diagnostic context across SDK boundaries.

![Temporal Failure protobuf fields](figures/temporal-failure-protobuf.png)

**Figure:** The `Failure` message includes diagnostic fields, a nested cause, and failure-specific information. Source: [Temporal Error Model Demo, 1:07](https://youtu.be/jMbHtj47x50?t=67).

Important fields shown in the figure include:

| Field | Purpose |
| :--- | :--- |
| `message` | Human-readable failure description. |
| `source` | Identifies the origin, such as the originating SDK. |
| `stack_trace` | Stack trace supplied by the originating SDK, when available. |
| `encoded_attributes` | Payload used to encode failure attributes when configured. |
| `cause` | Another `Failure`, allowing nested failures to retain their causal chain. |
| Failure-specific information | Describes an application failure, timeout, cancellation, Activity failure, or another supported failure kind. |

The receiving SDK reconstructs errors in its own language from this representation. **The original message and cause can survive even though the native error class changes.**

### Demo: Python Activity, Java Workflow, Go Client

The local **`01-error-propagation/`** application demonstrates three SDKs participating in one execution:

![Go starter invoking a Java Workflow that executes a failing Python Activity](figures/polyglot-error-propagation.png)

**Figure:** Requests flow from the Go starter through the Java Workflow to the Python Activity; failures propagate back toward the starter. The diagram abstracts away the Temporal Service and Worker communication. Source: [Temporal Error Model Demo, 1:22](https://youtu.be/jMbHtj47x50?t=82).

#### 1. The Python Activity Fails

In `01-error-propagation/activity/activities.py`, `compose_greeting` always raises an application error:

```python
raise ApplicationError(
    f"Failure from Python Activity: Hello {name}!", non_retryable=True
)
```

**Meaning:** The Activity fails with a descriptive message. `non_retryable=True` prevents repeated attempts, so the Workflow can receive the failure without waiting through retries.

#### 2. The Java Workflow Handles the Activity Failure

In `01-error-propagation/workflow/src/main/java/greetingworkflow/GreetingWorkflowImpl.java`, the Workflow invokes the Activity by its registered name and catches `ActivityFailure`:

```java
try {
  greetingResult = activity.execute("compose_greeting", String.class, name);
} catch (ActivityFailure e) {
  throw ApplicationFailure.newFailureWithCause(
      "Failure from Java Workflow", "ErrorPropagationDemo", e);
}
```

**Meaning:** The Java SDK surfaces the unsuccessful Activity outcome as an `ActivityFailure`, with the Python application failure as its cause. The Workflow creates an `ApplicationFailure` with type `ErrorPropagationDemo` and retains `e` as the cause. Throwing this Temporal application failure closes the Workflow Execution as failed.

The Workflow could instead handle the Activity failure with business recovery logic, or propagate the original Temporal failure. **An Activity failure does not force the Workflow to fail; the Workflow's handling determines that outcome.** Arbitrary Java exceptions do not necessarily fail the Workflow Execution under the SDK's default behavior, so the explicit `ApplicationFailure` matters here.

#### 3. The Go Client Receives the Workflow Failure

In `01-error-propagation/starter/main.go`, the client starts the Java Workflow by type name:

```go
we, err := c.ExecuteWorkflow(context.Background(), options, "GreetingWorkflow", os.Args[1])
```

**Meaning:** The Go client requests execution of the registered Java Workflow Type. An error from this call concerns the start request; it is separate from the eventual Workflow outcome.

The starter then waits for that outcome:

```go
var result string
err = we.Get(context.Background(), &result)
if err != nil {
	log.Fatalln("Unable get workflow result", err)
}
```

**Meaning:** `Get` returns an error because the Workflow Execution failed. The client must handle that error rather than use `result` as a successful greeting.

### Inspecting the Failure Chain

The demo preserves the causal chain through each boundary:

```text
Go WorkflowExecutionError
└── ApplicationError: Failure from Java Workflow
    └── ActivityError
        └── ApplicationError: Failure from Python Activity: Hello <name>!
```

The wrappers provide execution context, while the innermost cause identifies the original failure. The demo's client output exposes the nested error messages; the **Web UI** also lets you inspect the failure details and available stack traces from the Activity and Workflow.

Preserve the original cause when adding higher-level context. Replacing an error with an unrelated message would discard the connection between the Workflow failure and the underlying Activity failure.

### Running the Error Propagation Demo

Run all demo commands from the course directory, **`03-error-handling-strategy/`**. You need Docker with Compose, Go, Python 3, `uv`, a JDK compatible with the Java dependencies, and Maven (`mvn`). The shared **`temporal/flake.nix`** provides Go, Python, `uv`, **Java 25**, and Maven configured to use that JDK.

Before running the demo, approve the shared `.envrc` once with `direnv allow` from **`temporal/`**. With the shell's direnv integration enabled, these tools load automatically in the course directories. Alternatively, enter the shell from `temporal/` with `nix develop path:.`, then change into `03-error-handling-strategy/`. Docker must be available and its daemon running separately.

**Files and execution roles:**

| File | Role |
| :--- | :--- |
| `01-error-propagation/activity/activities.py` | Python Activity that deliberately raises a non-retryable application error. |
| `01-error-propagation/activity/worker.py` | Connects to `localhost:7233` in namespace `default`, polls `errors-demo`, and registers `compose_greeting`. |
| `01-error-propagation/activity/requirements.txt` | Pinned Python dependencies installed into the demo's local `.venv`. |
| `01-error-propagation/workflow/src/main/java/greetingworkflow/GreetingWorkflow.java` | Java Workflow interface defining the `GreetingWorkflow` type. |
| `01-error-propagation/workflow/src/main/java/greetingworkflow/GreetingWorkflowImpl.java` | Invokes `compose_greeting` and wraps its failure while retaining the cause. |
| `01-error-propagation/workflow/src/main/java/greetingworkflow/GreetingWorker.java` | Connects to the local Temporal Service and registers the Java Workflow on `errors-demo`. |
| `01-error-propagation/workflow/pom.xml` | Java dependencies and compilation configuration. |
| `01-error-propagation/starter/main.go` | Go client that starts `GreetingWorkflow` and waits for its result. |
| `01-error-propagation/starter/go.mod` | Separate Go module for the starter; the Makefile runs Go from this directory. |
| `docker-compose-dev.yml` | Docker-based Temporal dev server, exposing service port `7233` and Web UI port `8233`, with persistent storage. |
| `Makefile` | Setup, Worker, starter, and history commands. |

Both Workers use the same Task Queue name, **`errors-demo`**, but execute different task types: the Java Worker runs Workflow Tasks, and the Python Worker runs Activity Tasks. All three SDKs connect to the same local Temporal Service in namespace `default`.

#### 1. Start Temporal and Prepare Python

```bash
make temporal-up
make temporal-logs
make 01-error-propagation-python-setup
```

The setup target creates **`01-error-propagation/activity/.venv`** using the available `python3` and installs the pinned requirements with `uv pip`. No shell activation is needed: the Worker target invokes that environment's Python directly.

The Docker server uses the same ports and container name as previous courses. If a previous course's server is still running, use that server or stop it with its `make temporal-down` before starting this one.

#### 2. Start Both Workers

In one terminal:

```bash
make 01-error-propagation-python-worker
```

In a second terminal:

```bash
make 01-error-propagation-java-worker
```

The Java target compiles the project before running `greetingworkflow.GreetingWorker` through Maven. Leave both Workers running; each waits for tasks until stopped with **Ctrl-C**.

#### 3. Run the Go Starter

In a third terminal:

```bash
make 01-error-propagation-start
```

The default name is `Andy`. Override it when needed:

```bash
make 01-error-propagation-start NAME="Andy Toma"
```

The target runs `go -C 01-error-propagation/starter run . "$(NAME)"`, selecting the starter's own Go module. Its SDK dependency is already declared; no separate `go get` step is needed.

**Expected outcome:** The Workflow starts with Workflow ID `errors-demo`, then fails intentionally. The Python Activity raises its non-retryable error, the Java Workflow wraps it, and the Go starter logs the unsuccessful result and exits nonzero. Consequently, `make` reports a target failure; this is the intended demonstration, not a setup failure. A connection error or an execution that never progresses instead indicates a server, Worker, or routing problem.

### Observing the Results

Inspect the failure at each boundary:

1. **Python Worker terminal:** Look for the Activity failure and its Python stack trace.
2. **Java Worker terminal:** Inspect the Workflow failure and the preserved cause originating in Python.
3. **Go starter terminal:** Read the nested error messages from both the Java Workflow and Python Activity. The starter prints the returned error; it does not explicitly traverse and print each SDK error's stack-trace field.
4. **Web UI:** Open http://localhost:8233, select namespace `default`, and open the execution with Workflow ID **`errors-demo`**. Inspect the failed Events, especially `ActivityTaskFailed` and `WorkflowExecutionFailed`, for failure details, causes, and available stack traces.

Inspect the same history from the terminal:

```bash
make 01-error-propagation-history
make 01-error-propagation-history-detailed
```

The detailed view exposes Event attributes and nested failure information. If you run the starter again after the previous execution has closed, inspect the latest Run ID: the starter reuses `errors-demo`, but each run has its own identity.

When finished, stop both Workers with **Ctrl-C** and run `make temporal-down` to stop the Docker server. The Compose volume retains its database.

### Error Propagation Demo Commands

| Command | Purpose |
| :--- | :--- |
| `make temporal-up` | Start the Docker-based Temporal dev server. |
| `make temporal-down` | Stop the server while retaining its data volume. |
| `make temporal-logs` | Show Temporal server logs. |
| `make 01-error-propagation-python-setup` | Create the local Python environment and install the pinned requirements. |
| `make 01-error-propagation-python-worker` | Run the Python Activity Worker. |
| `make 01-error-propagation-java-worker` | Compile and run the Java Workflow Worker. |
| `make 01-error-propagation-start NAME="Andy Toma"` | Start the Workflow from Go and observe its intentional failure. |
| `make 01-error-propagation-history` | Show history for `errors-demo`. |
| `make 01-error-propagation-history-detailed` | Show detailed history, including failure attributes. |
