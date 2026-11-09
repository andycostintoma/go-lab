.PHONY: temporal-up temporal-down temporal-logs \
	01-error-propagation-python-setup 01-error-propagation-python-worker \
	01-error-propagation-java-worker 01-error-propagation-start \
	01-error-propagation-history 01-error-propagation-history-detailed

NAME ?= Andy

temporal-up:
	docker compose -f docker-compose-dev.yml up -d

temporal-down:
	docker compose -f docker-compose-dev.yml down

temporal-logs:
	docker compose -f docker-compose-dev.yml logs temporal

01-error-propagation-python-setup:
	uv venv --python python3 01-error-propagation/activity/.venv
	uv pip install --python 01-error-propagation/activity/.venv/bin/python \
		-r 01-error-propagation/activity/requirements.txt

01-error-propagation-python-worker:
	01-error-propagation/activity/.venv/bin/python 01-error-propagation/activity/worker.py

01-error-propagation-java-worker:
	mvn -f 01-error-propagation/workflow/pom.xml compile exec:java \
		-Dexec.mainClass=greetingworkflow.GreetingWorker

01-error-propagation-start:
	go -C 01-error-propagation/starter run . "$(NAME)"

01-error-propagation-history:
	docker compose -f docker-compose-dev.yml exec temporal \
		temporal workflow show --workflow-id errors-demo

01-error-propagation-history-detailed:
	docker compose -f docker-compose-dev.yml exec temporal \
		temporal workflow show --workflow-id errors-demo --detailed
