// One worker per pair of files. Replacing or clearing a pair also drops its
// cached workbooks and cancels any outstanding requests.
let worker, requestId = 0
const pending = new Map()
function stopWorker(reason = '复核已取消') {
  worker?.terminate()
  worker = null
  for (const request of pending.values()) request.reject(Error(reason))
  pending.clear()
}
function startWorker() {
  if (!window.Worker) throw Error('此浏览器不支持 Web Worker，请使用新版浏览器打开离线页面。')
  const url = URL.createObjectURL(new Blob([workerSource],{type:'text/javascript'}))
  try { worker = new Worker(url) }
  finally { URL.revokeObjectURL(url) }
  worker.onmessage = ({data}) => {
    const request = pending.get(data.id)
    if (!request) return
    if (data.progress) {
      request.onProgress?.(data.progress)
      return
    }
    pending.delete(data.id)
    if (data.error) request.reject(Error(data.error))
    else request.resolve(data.value)
  }
  worker.onmessageerror = worker.onerror = event => {
    if (event.target !== worker) return
    stopWorker('后台处理异常，请重新选择文件或样例。')
    clearFields()
    reset('后台处理异常，请重新选择文件或样例。',true)
  }
}
function ask(op, args = {}, onProgress) {
  return new Promise((resolve,reject) => {
    if (!worker) throw Error('请重新选择文件或样例。')
    const id = ++requestId
    worker.postMessage({id,op,...args})
    pending.set(id,{resolve,reject,onProgress})
  })
}
