<template>
  <div class="app-container seat-page" v-loading="loading">
    <div class="page-head">
      <div>
        <h2>座位治理 · 演示看板</h2>
        <p>RuoYi 平台原型：座位状态、清收队列、证据入口。当前为演示数据。</p>
      </div>
      <el-button type="primary" plain @click="loadAll">刷新数据</el-button>
    </div>

    <el-tabs v-model="activeTab" class="seat-tabs">
      <el-tab-pane label="座位看板" name="board">

    <el-row :gutter="14" class="stat-row">
      <el-col :span="6" v-for="card in statCards" :key="card.label">
        <el-card shadow="hover" class="stat-card">
          <div class="stat-value" :class="card.accent">{{ card.value }}</div>
          <div class="stat-label">{{ card.label }}</div>
          <div class="stat-note">{{ card.note }}</div>
        </el-card>
      </el-col>
    </el-row>

    <el-card shadow="never" class="panel">
      <template #header>
        <div class="panel-head">
          <span>座位地图 · A区</span>
          <span class="panel-sub">10 个桌面 ROI，状态来自 seat 表</span>
        </div>
      </template>
      <div class="legend">
        <span v-for="item in legend" :key="item.key" class="legend-item">
          <i :class="['dot', item.key]"></i>{{ item.label }}
        </span>
      </div>
      <div class="seat-grid">
        <div v-for="seat in seats" :key="seat.code" :class="['seat-card', seat.status]">
          <div class="seat-top">
            <span class="seat-code">{{ seat.code }}</span>
            <el-tag size="small" effect="dark" :type="tagType(seat.status)">{{ statusLabel(seat.status) }}</el-tag>
          </div>
          <div class="seat-reader">{{ seat.readerName || '未绑定' }}</div>
          <div class="seat-meta">
            <span v-if="seat.ticketId">工单 #{{ seat.ticketId }}</span>
            <span v-else>无待处理工单</span>
          </div>
        </div>
      </div>
    </el-card>

    <el-card shadow="never" class="panel">
      <template #header>
        <div class="panel-head">
          <span>清收队列</span>
          <span class="panel-sub">无主占用优先；清收必须人工确认</span>
        </div>
      </template>
      <el-table :data="tickets" stripe style="width: 100%">
        <el-table-column prop="priority" label="优先级" width="82" />
        <el-table-column prop="seatCode" label="座位" width="90" />
        <el-table-column prop="type" label="类型" width="110">
          <template #default="{ row }">{{ row.type === 'no_owner' ? '无主占用' : '疑似占座' }}</template>
        </el-table-column>
        <el-table-column prop="readerName" label="读者" width="100">
          <template #default="{ row }">{{ row.readerName || '—' }}</template>
        </el-table-column>
        <el-table-column prop="status" label="状态" width="110">
          <template #default="{ row }">
            <el-tag size="small" :type="ticketTagType(row.status)">{{ ticketStatusLabel(row.status) }}</el-tag>
          </template>
        </el-table-column>
        <el-table-column prop="detectedAt" label="判定时间" min-width="160" />
        <el-table-column prop="lockerCode" label="柜号" width="90">
          <template #default="{ row }">{{ row.lockerCode || '—' }}</template>
        </el-table-column>
        <el-table-column label="操作" width="90">
          <template #default="{ row }">
            <el-button link type="primary" @click="openDetail(row)">查看</el-button>
          </template>
        </el-table-column>
      </el-table>
    </el-card>

      </el-tab-pane>
      <el-tab-pane label="实时视频" name="video">
        <SeatVideo />
      </el-tab-pane>
    </el-tabs>

    <el-dialog v-model="dialogVisible" title="清收工单详情" width="560px">
      <el-descriptions v-if="selected" :column="2" border>
        <el-descriptions-item label="工单">#{{ selected.ticketId }}</el-descriptions-item>
        <el-descriptions-item label="座位">{{ selected.seatCode }}</el-descriptions-item>
        <el-descriptions-item label="类型">{{ selected.type === 'no_owner' ? '无主占用' : '疑似占座' }}</el-descriptions-item>
        <el-descriptions-item label="状态">{{ ticketStatusLabel(selected.status) }}</el-descriptions-item>
        <el-descriptions-item label="读者">{{ selected.readerName || '—' }}</el-descriptions-item>
        <el-descriptions-item label="柜号">{{ selected.lockerCode || '—' }}</el-descriptions-item>
        <el-descriptions-item label="原因" :span="2">{{ selected.reason }}</el-descriptions-item>
        <el-descriptions-item label="备注" :span="2">{{ selected.notes || '—' }}</el-descriptions-item>
      </el-descriptions>
      <template #footer>
        <el-button @click="dialogVisible = false">关闭</el-button>
        <el-button v-if="selected && selected.status === 'queued'" @click="act('cancel')">模拟回馆撤销</el-button>
        <el-button v-if="selected && selected.status === 'queued'" type="primary" @click="act('collect')">确认清收</el-button>
        <el-button v-if="selected && selected.status === 'collected'" type="primary" @click="act('claim')">认领核销</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup>
import { computed, onMounted, ref } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import request from '@/utils/request'
import SeatVideo from './SeatVideo.vue'

const activeTab = ref('board')
const loading = ref(false)
const seats = ref([])
const tickets = ref([])
const summary = ref({})
const dialogVisible = ref(false)
const selected = ref(null)

const statCards = computed(() => [
  { label: '座位总数', value: summary.value.seatCount ?? '—', note: 'A区 10 个桌面', accent: 'red' },
  { label: '当前使用', value: summary.value.inUse ?? '—', note: '在馆且已绑定', accent: 'blue' },
  { label: '待处理', value: summary.value.pendingCollect ?? '—', note: '疑似 / 无主 / 待清收', accent: 'orange' },
  { label: '队列工单', value: summary.value.queuedTickets ?? '—', note: '其中 1 条无主优先', accent: 'red' }
])

const legend = [
  { key: 'free', label: '空闲' },
  { key: 'in_use', label: '使用中' },
  { key: 'left_unreleased', label: '离馆未释放' },
  { key: 'suspected', label: '疑似占座' },
  { key: 'no_owner', label: '无主占用' },
  { key: 'pending_collection', label: '待清收' },
  { key: 'collected', label: '已清收' }
]

const statusMap = {
  free: '空闲',
  in_use: '使用中',
  left_unreleased: '离馆未释放',
  suspected: '疑似占座',
  no_owner: '无主占用',
  pending_collection: '待清收',
  collected: '已清收'
}
const ticketStatusMap = {
  candidate: '候选',
  queued: '排队中',
  collected: '已清收',
  claimed: '已认领',
  abandoned: '已弃置',
  cancelled: '已撤销'
}

function statusLabel(s) { return statusMap[s] || s }
function ticketStatusLabel(s) { return ticketStatusMap[s] || s }
function tagType(s) {
  return ({ free: 'info', in_use: 'success', left_unreleased: 'warning', suspected: 'warning', no_owner: 'danger', pending_collection: 'danger', collected: 'info' })[s] || 'info'
}
function ticketTagType(s) {
  return ({ queued: 'warning', collected: 'success', claimed: 'info', cancelled: 'info' })[s] || 'info'
}
function openDetail(row) {
  selected.value = row
  dialogVisible.value = true
}

async function act(action) {
  if (!selected.value) return
  const labels = { collect: '确认清收', cancel: '模拟回馆撤销', claim: '认领核销' }
  try {
    await ElMessageBox.confirm(labels[action] + '：工单 #' + selected.value.ticketId + '？', '演示操作', {
      type: 'warning',
      confirmButtonText: '确认',
      cancelButtonText: '取消'
    })
    await request({ url: '/seat/demo/tickets/' + selected.value.ticketId + '/' + action, method: 'post' })
    ElMessage.success(labels[action] + '成功')
    dialogVisible.value = false
    await loadAll()
  } catch (e) {
    if (e !== 'cancel' && e !== 'close') {
      ElMessage.error((e && e.message) || '操作失败')
    }
  }
}

async function loadAll() {
  loading.value = true
  try {
    const [s, m, t] = await Promise.all([
      request({ url: '/seat/demo/summary', method: 'get' }),
      request({ url: '/seat/demo/map', method: 'get' }),
      request({ url: '/seat/demo/tickets', method: 'get' })
    ])
    summary.value = s.data || {}
    seats.value = (m.data && m.data.seats) || []
    tickets.value = (t.data && t.data.items) || []
  } finally {
    loading.value = false
  }
}

onMounted(loadAll)
</script>

<style scoped>
.seat-page { background: #f5f6f8; min-height: calc(100vh - 84px); }
.seat-tabs { margin-top: -4px; }
.seat-tabs :deep(.el-tabs__header) { margin-bottom: 14px; }
.page-head { display: flex; justify-content: space-between; align-items: flex-start; margin-bottom: 14px; }
.page-head h2 { margin: 0 0 6px; color: #1f2329; font-size: 24px; }
.page-head p { margin: 0; color: #8c8c8c; font-size: 13px; }
.stat-row { margin-bottom: 2px; }
.stat-card { border-radius: 10px; }
.stat-value { font-size: 32px; font-weight: 700; line-height: 1.1; }
.stat-value.red { color: #c00000; }
.stat-value.blue { color: #1f4e79; }
.stat-value.orange { color: #ba7517; }
.stat-label { margin-top: 8px; font-size: 14px; color: #1f2329; }
.stat-note { margin-top: 4px; font-size: 12px; color: #8c8c8c; }
.panel { margin-top: 16px; border-radius: 10px; }
.panel-head { display: flex; align-items: baseline; justify-content: space-between; }
.panel-sub { color: #8c8c8c; font-size: 12px; }
.legend { display: flex; flex-wrap: wrap; gap: 14px; margin-bottom: 14px; color: #595959; font-size: 12px; }
.legend-item { display: inline-flex; align-items: center; gap: 6px; }
.dot { width: 9px; height: 9px; border-radius: 50%; display: inline-block; }
.dot.free { background: #d9d9d9; }
.dot.in_use { background: #2e754f; }
.dot.left_unreleased { background: #ba7517; }
.dot.suspected { background: #e6a23c; }
.dot.no_owner { background: #c00000; }
.dot.pending_collection { background: #8b1a1a; }
.dot.collected { background: #1f4e79; }
.seat-grid { display: grid; grid-template-columns: repeat(5, 1fr); gap: 12px; }
.seat-card { border: 1px solid #e6e8eb; border-radius: 10px; padding: 12px; background: #fff; min-height: 98px; }
.seat-card.in_use { border-left: 4px solid #2e754f; }
.seat-card.left_unreleased { border-left: 4px solid #ba7517; }
.seat-card.suspected { border-left: 4px solid #e6a23c; background: #fffaf2; }
.seat-card.no_owner { border-left: 4px solid #c00000; background: #fff5f5; }
.seat-card.pending_collection { border-left: 4px solid #8b1a1a; background: #fff1f1; }
.seat-card.collected { border-left: 4px solid #1f4e79; background: #f5f8fc; }
.seat-top { display: flex; justify-content: space-between; align-items: center; }
.seat-code { font-size: 18px; font-weight: 700; color: #1f2329; }
.seat-reader { margin-top: 10px; color: #595959; font-size: 13px; }
.seat-meta { margin-top: 8px; color: #8c8c8c; font-size: 12px; }
</style>