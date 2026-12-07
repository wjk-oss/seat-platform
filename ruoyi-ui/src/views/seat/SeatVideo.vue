<template>
  <el-card shadow="never" class="video-panel">
    <template #header>
      <div class="video-head">
        <div>
          <span>实时视频流 · 临时演示模块</span>
          <span class="video-sub">WebSocket JPEG 帧 + 前端框叠加；无流时自动使用本地演示帧</span>
        </div>
        <el-tag :type="statusType" effect="dark">{{ statusText }}</el-tag>
      </div>
    </template>

    <div class="video-toolbar">
      <el-input v-model="wsUrl" class="url-input" placeholder="ws://127.0.0.1:8081/video/client/camera1" />
      <el-button type="primary" :disabled="status === 'connected'" @click="connect">连接流</el-button>
      <el-button :disabled="status !== 'connected'" @click="disconnect">断开</el-button>
      <el-switch v-model="drawBoxes" active-text="绘制框" />
      <span class="meta" v-if="metaText">{{ metaText }}</span>
    </div>

    <div class="video-wrap">
      <canvas ref="canvasRef" class="video-canvas"></canvas>
      <div v-if="!hasFrame" class="video-empty">
        <div>等待视频帧...</div>
        <div class="video-empty-sub">可连接 robot平台 WebSocket，或使用本地演示帧</div>
      </div>
    </div>

    <div class="video-note">
      协议参考 robot平台 /video/client/{cameraId}：二进制 JPEG 帧 + 文本 detect 元数据。
      当前框由前端按演示坐标叠加；接入真实 YOLO 坐标后可替换为检测框。
    </div>
  </el-card>
</template>

<script setup>
import { onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { ElMessage } from 'element-plus'

const canvasRef = ref(null)
const wsUrl = ref('ws://127.0.0.1:8081/video/client/camera1')
const status = ref('idle')
const drawBoxes = ref(true)
const hasFrame = ref(false)
const metaText = ref('')

let ws = null
let demoTimer = null
let currentImage = null
let currentBoxes = []
let frameIndex = 0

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
  },
  {
    src: '/demo/04-multi-objects.jpg',
    label: '多桌非空',
    boxes: [
      { x: 0.25, y: 0.58, w: 0.17, h: 0.16, label: 'A-07' },
      { x: 0.62, y: 0.32, w: 0.14, h: 0.18, label: 'A-05' }
    ]
  }
]

const statusMap = {
  idle: { text: '演示流', type: 'info' },
  connecting: { text: '连接中', type: 'warning' },
  connected: { text: 'WebSocket 已连接', type: 'success' },
  closed: { text: '已断开', type: 'info' },
  error: { text: '连接失败', type: 'danger' }
}
const statusText = ref(statusMap.idle.text)
const statusType = ref(statusMap.idle.type)
watch(status, (v) => {
  const item = statusMap[v] || statusMap.idle
  statusText.value = item.text
  statusType.value = item.type
})

function draw() {
  const canvas = canvasRef.value
  if (!canvas) return
  const ctx = canvas.getContext('2d')
  ctx.clearRect(0, 0, canvas.width, canvas.height)
  if (!currentImage) return
  ctx.drawImage(currentImage, 0, 0, canvas.width, canvas.height)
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
    ctx.fillRect(x, Math.max(0, y - 24), Math.min(160, w + 20), 22)
    ctx.fillStyle = '#ffffff'
    ctx.font = '14px Microsoft YaHei'
    ctx.fillText(box.label || 'box', x + 6, Math.max(15, y - 8))
  })
}

function showImage(img, boxes) {
  currentImage = img
  currentBoxes = boxes || []
  const canvas = canvasRef.value
  if (!canvas) return
  const maxW = 960
  const scale = Math.min(1, maxW / img.naturalWidth)
  canvas.width = img.naturalWidth * scale
  canvas.height = img.naturalHeight * scale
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
  const loaded = []
  for (const frame of frames) {
    const item = await loadDemoImage(frame)
    if (item) loaded.push(item)
  }
  if (!loaded.length) return
  let idx = 0
  const tick = () => {
    if (status.value === 'connected') return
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

function connect() {
  disconnect()
  try {
    status.value = 'connecting'
    ws = new WebSocket(wsUrl.value)
    ws.binaryType = 'arraybuffer'
    ws.onopen = () => {
      status.value = 'connected'
      stopDemo()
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
      ElMessage.warning('视频流连接失败，已切回本地演示帧')
      startDemo()
    }
    ws.onclose = () => {
      if (status.value !== 'error') status.value = 'closed'
      if (!demoTimer) startDemo()
    }
  } catch (e) {
    status.value = 'error'
    ElMessage.warning('无法连接，使用本地演示帧')
    startDemo()
  }
}

function disconnect() {
  if (ws) {
    ws.onclose = null
    ws.close()
    ws = null
  }
  if (status.value === 'connected') status.value = 'closed'
  if (!demoTimer) startDemo()
}

watch(drawBoxes, () => draw())

onMounted(async () => {
  await startDemo()
})

onBeforeUnmount(() => {
  stopDemo()
  if (ws) {
    ws.onclose = null
    ws.close()
    ws = null
  }
})
</script>

<style scoped>
.video-panel { border-radius: 10px; }
.video-head { display: flex; justify-content: space-between; align-items: center; gap: 12px; }
.video-sub { margin-left: 10px; color: #8c8c8c; font-size: 12px; font-weight: normal; }
.video-toolbar { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; margin-bottom: 12px; }
.url-input { width: 430px; }
.meta { color: #8c8c8c; font-size: 12px; }
.video-wrap { position: relative; background: #101418; border-radius: 8px; min-height: 420px; display: flex; align-items: center; justify-content: center; overflow: hidden; }
.video-canvas { width: 100%; max-height: 540px; object-fit: contain; display: block; }
.video-empty { position: absolute; color: #9aa4b2; text-align: center; }
.video-empty-sub { margin-top: 8px; color: #6b7480; font-size: 12px; }
.video-note { margin-top: 10px; color: #8c8c8c; font-size: 12px; line-height: 1.7; }
</style>
