package com.privatesmsforwarder.app

import android.app.job.JobParameters
import android.app.job.JobService

/**
 * Native Android JobScheduler worker for persistent offline SMS retry jobs.
 */
class ForwardRetryJobService : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        ForwardingEngine.executeAsync {
            val reschedule = try {
                ForwardingEngine.processPendingQueue(applicationContext)
            } catch (_: Throwable) {
                true
            }
            jobFinished(params, reschedule)
        }
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean = true
}
