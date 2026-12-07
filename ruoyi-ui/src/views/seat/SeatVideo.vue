<template>
  <el-card shadow="never" class="video-panel">
    <template #header>
      <div class="video-head">
        <div>
          <span>实时视频流 · 模拟监控</span>
          <span class="video-sub">图书馆内部录像 + 前端框叠加；可切换 robot 平台 WebSocket</span>
        </div>
        <el-tag :type="statusType" effect="dark">{{ statusText }}</el-tag>
      </div>
    </template>

    <div class="video-toolbar">
      <el-button :type="sourceMode === 'video' ? 'primary' : 'default'" @click="startLocalVideo">图书馆录像</el-button>
      <el-input v-model="wsUrl" class="url-input" placeholder="ws://127.0.0.1:8081/video/client/camera1" />
      <el-button type="primary" :disabled="status === 'connected'" @click="connect">连接流</el-button>
      <el-button :disabled="status !== 'connected'" @click="disconnect">断开</el-button>
      <el-switch v-model="drawBoxes" active-text="绘制框" />
      <span class="meta" v-if="metaText">{{ metaText }}</span>
    </div>

    <div class="video-wrap">
      <video
        ref="videoRef"
        class="source-video"
        src="/video/library-demo.mp4"
        muted
        loop
        playsinline
        preload="auto"
        @loadedmetadata="onVideoMetadata"
        @error="onVideoError"
      ></video>
      <canvas ref="canvasRef" class="video-canvas"></canvas>
      <div v-if="!hasFrame" class="video-empty">
        <div>等待视频帧...</div>
        <div class="video-empty-sub">本地录像加载中，或连接 robot平台 WebSocket</div>
      </div>
    </div>

    <div class="video-note">
      视频素材：Pexels #9569475（图书馆内景，公开素材，模拟监控）。当前框为前端演示坐标；
      真实检测需接 Worker / robot平台坐标。WebSocket 协议参考 robot平台 /video/client/{cameraId}。
    </div>
  </el-card>
</template>

<script setup>
import { onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { ElMessage } from 'element-plus'

const canvasRef = ref(null)
const videoRef = ref(null)
const wsUrl = ref('ws://127.0.0.1:8081/video/client/camera1')
const status = ref('local')
const sourceMode = ref('video')
const drawBoxes = ref(true)
const hasFrame = ref(false)
const metaText = ref('')

let ws = null
let demoTimer = null
let rafId = null
let currentImage = null
let currentBoxes = []
let videoReady = false

const libraryBoxes = [
  { x: 0.235, y: 0.30, w: 0.15, h: 0.52, label: '读者 1' },
  { x: 0.435, y: 0.28, w: 0.14, h: 0.54, label: '读者 2' },
  { x: 0.615, y: 0.31, w: 0.16, h: 0.51, label: '读者 3' }
]

const frames = [
  { src: '/demo/base.jpg', label: 'base 空桌', boxes: [] },
  {
    src: '/demo/02-in-use.jpg',
    label: '2b2p 在座',
    boxes: [
      { x: 0.43, y: 0.42, w: 0.07, h: 0.22, label: '人' },
      { x: 0.46, y: 0.54, w: 0.07, h: 0.08, label: '桌面物品' }
    ]
  },
  {
    src: '/demo/03-left-objects.jpg',
    label: '3b0p 人走物留',
    boxes: [{ x: 0.25, y: 0.58, w: 0.17, h: 0.16, label: 'A-07 物品' }]
  }
]

const statusMap = {
  local: { text: '本地录像', type: 'success' },
  demo: { text: '演示帧', type: 'info' },
  connecting: { text: '连接中', type: 'warning' },
  connected: { text: 'WebSocket 已连接', type: 'success' },
  closed: { text: '已断开', type: 'info' },
  error: { text: '连接失败', type: 'danger' }
}
const statusText = ref(statusMap.local.text)
const statusType = ref(statusMap.local.type)
watch(status, (v) => {
  const item = statusMap[v] || statusMap.local
  statusText.value = item.text
  statusType.value = item.type
})

function setCanvasSize(w, h) {
  const canvas = canvasRef.value
  if (!canvas || !w || !h) return
  const maxW = 960
  const scale = Math.min(1, maxW / w)
  const nw = Math.round(w * scale)
  const nh = Math.round(h * scale)
  if (canvas.width !== nw || canvas.height !== nh) {
    canvas.width = nw
    canvas.height = nh
  }
}

function draw() {
  const canvas = canvasRef.value
  if (!canvas) return
  const ctx = canvas.getContext('2d')
  ctx.clearRect(0, 0, canvas.width, canvas.height)

  let drawn = false
  const video = videoRef.value
  if (sourceMode.value === 'video' && video && video.readyState >= 2) {
    setCanvasSize(video.videoWidth, video.videoHeight)
    ctx.drawImage(video, 0, 0, canvas.width, canvas.height)
    currentBoxes = libraryBoxes
    drawn = true
  } else if (currentImage) {
    ctx.drawImage(currentImage, 0, 0, canvas.width, canvas.height)
    drawn = true
  }
  if (!drawn) return
  hasFrame.value = true
  if (!drawBoxes.value) return

  currentBoxes.forEach((box) => {
    const x = box.x * canvas.width
    const y = box.y * canvas.height
    const w = box.w * canvas.width
    const h = box.h * canvas.height
    ctx.strokeStyle = '#ff3b30'
    ctx.lineWidth = 3
    ctx.strokeRect(x, y, w, h)
    ctx.fillStyle = 'rgba(192, 0, 0, 0.9)'
    ctx.fillRect(x, Math.max(0, y - 24), Math.min(160, w + 30), 22)
    ctx.fillStyle = '#ffffff'
    ctx.font = '14px Microsoft YaHei'
    ctx.fillText(box.label || 'box', x + 6, Math.max(15, y - 8))
  })
}

function loopVideo() {
  if (sourceMode.value !== 'video') return
  const video = videoRef.value
  if (video && video.readyState >= 2) {
    videoReady = true
    draw()
  }
  rafId = requestAnimationFrame(loopVideo)
}

function stopVideoLoop() {
  if (rafId) {
    cancelAnimationFrame(rafId)
    rafId = null
  }
}

function onVideoMetadata() {
  videoReady = true
  const video = videoRef.value
  if (video) setCanvasSize(video.videoWidth, video.videoHeight)
  draw()
}

function onVideoError() {
  ElMessage.warning('本地录像加载失败，切换到演示帧')
  startDemo()
}

function startLocalVideo() {
  closeWs()
  stopDemo()
  stopVideoLoop()
  sourceMode.value = 'video'
  status.value = 'local'
  currentImage = null
  currentBoxes = libraryBoxes
  metaText.value = '图书馆内部录像（公开素材，模拟监控）'
  const video = videoRef.value
  if (!video) {
    startDemo()
    return
  }
  video.play().then(() => {
    videoReady = true
    loopVideo()
  }).catch(() => {
    startDemo()
  })
}

function stopLocalVideo() {
  stopVideoLoop()
  const video = videoRef.value
  if (video) {
    try { video.pause() } catch (e) { /* ignore */ }
  }
}

function showImage(img, boxes) {
  currentImage = img
  currentBoxes = boxes || []
  setCanvasSize(img.naturalWidth, img.naturalHeight)
  hasFrame.value = true
  draw()
}

function loadDemoImage(frame) {
  return new Promise((resolve) => {
    const img = new Image()
    img.onload = () => resolve({ img, frame })
    img.onerror = () => resolve(null)
    img.src = frame.src
  })
}

async function startDemo() {
  stopDemo()
  stopLocalVideo()
  closeWs()
  sourceMode.value = 'demo'
  status.value = 'demo'
  metaText.value = '本地演示帧'
  const loaded = []
  for (const frame of frames) {
    const item = await loadDemoImage(frame)
    if (item) loaded.push(item)
  }
  if (!loaded.length) return
  let idx = 0
  const tick = () => {
    if (sourceMode.value !== 'demo') return
    const item = loaded[idx % loaded.length]
    idx += 1
    showImage(item.img, item.frame.boxes)
    metaText.value = '演示帧：' + item.frame.label
  }
  tick()
  demoTimer = setInterval(tick, 1800)
}

function stopDemo() {
  if (demoTimer) {
    clearInterval(demoTimer)
    demoTimer = null
  }
}

function closeWs() {
  if (ws) {
    ws.onclose = null
    ws.onerror = null
    ws.close()
    ws = null
  }
}

function connect() {
  stopLocalVideo()
  stopDemo()
  closeWs()
  sourceMode.value = 'ws'
  status.value = 'connecting'
  try {
    ws = new WebSocket(wsUrl.value)
    ws.binaryType = 'arraybuffer'
    ws.onopen = () => {
      status.value = 'connected'
      metaText.value = 'WebSocket 视频流已连接'
      ElMessage.success('视频流已连接')
    }
    ws.onmessage = (event) => {
      if (typeof event.data === 'string') {
        try {
          const meta = JSON.parse(event.data)
          if (meta && meta.type === 'detect') {
            metaText.value = '检测元数据：boxes=' + (meta.boxes ?? '--') + '，ms=' + (meta.ms ?? '--')
          }
        } catch (e) { /* ignore */ }
        return
      }
      const blob = new Blob([event.data], { type: 'image/jpeg' })
      const url = URL.createObjectURL(blob)
      const img = new Image()
      img.onload = () => {
        showImage(img, currentBoxes)
        URL.revokeObjectURL(url)
      }
      img.src = url
    }
    ws.onerror = () => {
      status.value = 'error'
      ElMessage.warning('视频流连接失败，切回图书馆录像')
      startLocalVideo()
    }
    ws.onclose = () => {
      if (sourceMode.value === 'ws') {
        status.value = 'closed'
        startLocalVideo()
      }
    }
  } catch (e) {
    status.value = 'error'
    ElMessage.warning('无法连接，使用图书馆录像')
    startLocalVideo()
  }
}

function disconnect() {
  closeWs()
  status.value = 'closed'
  startLocalVideo()
}

watch(drawBoxes, () => draw())

onMounted(() => {
  startLocalVideo()
})

onBeforeUnmount(() => {
  stopDemo()
  stopLocalVideo()
  closeWs()
})
</script>

<style scoped>
.video-panel { border-radius: 10px; }
.video-head { display: flex; justify-content: space-between; align-items: center; gap: 12px; }
.video-sub { margin-left: 10px; color: #8c8c8c; font-size: 12px; font-weight: normal; }
.video-toolbar { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; margin-bottom: 12px; }
.url-input { width: 390px; }
.meta { color: #8c8c8c; font-size: 12px; }
.video-wrap { position: relative; background: #101418; border-radius: 8px; min-height: 420px; display: flex; align-items: center; justify-content: center; overflow: hidden; }
.video-canvas { width: 100%; max-height: 540px; object-fit: contain; display: block; }
.video-empty { position: absolute; color: #9aa4b2; text-align: center; }
.video-empty-sub { margin-top: 8px; color: #6b7480; font-size: 12px; }
.video-note { margin-top: 10px; color: #8c8c8c; font-size: 12px; line-height: 1.7; }
.source-video { display: none; }
</style>
