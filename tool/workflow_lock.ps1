# 工具链共享宿主资源，锁名不能包含工作树路径。进程退出后由系统回收。
function Enter-HatuWorkflowLock {
    param([int]$TimeoutSeconds = 7200)
    $mutex = [Threading.Mutex]::new($false, 'Global\HatuCampusHub.Flutter')
    try {
        if (-not $mutex.WaitOne([TimeSpan]::FromSeconds($TimeoutSeconds))) {
            throw '等待湖应通构建与测试队列超时'
        }
    } catch [Threading.AbandonedMutexException] {
        Write-Warning '上一任务异常退出，已接管构建锁'
    } catch {
        $mutex.Dispose()
        throw
    }
    return $mutex
}
