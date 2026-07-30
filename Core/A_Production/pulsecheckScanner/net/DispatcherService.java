package net;

import java.util.List;
import java.util.concurrent.Callable;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import io.Logger;

public class DispatcherService {
	private final int THREAD_LIMIT = 5;
	private ExecutorService threadPool;
	private Logger logger;
	private int jobCount = 0;
	private Object jobCountLock = new Object();
	
	public DispatcherService() {
		threadPool = Executors.newFixedThreadPool(THREAD_LIMIT);
		logger = Logger.instance();
	}
	
	public DispatcherService(int threadLimit) {
		if (threadLimit <= 0) {
			threadLimit = THREAD_LIMIT;
		}
		threadPool = Executors.newFixedThreadPool(threadLimit);
		logger = Logger.instance();
	}
	
	public void addCommand(Runnable command) {
		logger.debug("Starting Runnable thread");
		this.taskOrCommandStarted();
		threadPool.execute(command);
	}
	
	public Future<?> addTask(Callable<?> task) {
		logger.debug("Starting Callable thread");
		this.taskOrCommandStarted();
		Future<?> submit = threadPool.submit(task);
		return submit;
	}
	
	// A thread started, keep track of the pending and queued thread count
	public void taskOrCommandStarted() {
		synchronized (jobCountLock) {
			jobCount++;
			logger.debug("Started task or command, job count is " + jobCount);
		}
	}
	
	// A thread finished
	public void taskOrCommandFinished() {
		synchronized (jobCountLock) {
			jobCount--;
			logger.debug("Finished task or command, job count is " + jobCount);
		}
	}
	
	// Return the number of running and queued thread tasks
	public int getJobCount() {
		synchronized (jobCountLock) {
			return jobCount;
		}
	}
	
	public void shutdown() {
		logger.debug("Shutting down threadpool");
		threadPool.shutdown();
		try {
			threadPool.awaitTermination(Long.MAX_VALUE, TimeUnit.NANOSECONDS);
		} catch (InterruptedException e) {
			logger.debug("[FAIL] could not shutdown threadpool");
			return;
		}
		logger.debug("[OK] threadpool shutdown");
	}
	
	public List<Runnable> shutdownNow() {
		return threadPool.shutdownNow();
	}
}
