#!/bin/bash
# Written by Nathan Glades <n.glades@unsw.edu.au>
# Structural Biology Facility, University of New South Wales

function get-queue() {
	squeue $@ --json | jq -r
}

function queue-length() {
	echo $QUEUE_DATA | jq '.jobs | length'
}

function get-job() {
	qlen=$(queue-length)
	for ((i=0; i<=qlen; i++))
	do
		job_id=$(echo $QUEUE_DATA | jq ".jobs[${i}].job_id")
		if [ ${job_id} == $1 ]; then
			echo $QUEUE_DATA | jq ".jobs[${i}]"
		fi
	done
}

function is-cs-job() {
	# Returns 0 if the job is a CryoSPARC job. Returns 1 if not
	cat /dev/stdin | jq -r .current_working_directory | grep "^.*cryosparc_master$" > /dev/null
	return $?
}

function get-job-json() {
	# Gets the CryoSPARC job.json file and outputs it to stdout. Takes in a job json
	input="$(cat /dev/stdin)"
	luser="$(echo $input | jq -r .mail_user)"
	prefix=""
	if [ ${NO_SU} -eq 0 ]; then
		prefix="sudo -u ${luser}"
	fi
	$prefix cat $(dirname $(echo $input | jq -r .standard_output))/job.json
}

function print-queue() {
	echo "JOBID TYPE CSJID STATE USER" >> $TMP_OUT
	qlen=$(queue-length)
	for ((i=0; i<=qlen; i++))
	do
		job_data="$(echo $QUEUE_DATA | jq .jobs[$i])"
		echo $job_data | is-cs-job
		if [ $? -eq 0 ]; then
			cs_job_data=$(echo $job_data | get-job-json)
			job_type=$(echo $cs_job_data | jq -r .spec.type)
			job_id=$(echo $job_data | jq -r .job_id)
			job_user=$(echo $job_data | jq -r .mail_user)
			job_state=$(echo $job_data | jq -r .job_state[0])
			cs_job_id=$(echo $cs_job_data | jq -r '.project_uid + "_" + .uid')
			echo "$job_id $job_type $cs_job_id $job_state $job_user" >> $TMP_OUT
		fi
	done
	column -t < $TMP_OUT
	rm $TMP_OUT
}

JOB_ID=$1
NO_SU=${NO_SU:-0} # Skips switch user
TMP_OUT=$(mktemp)
QUEUE_DATA="$(get-queue $@)"
print-queue

