<template>
  <div class="app-container seat-dashboard">
    <el-alert
      title="图书馆占座治理平台 · 阶段 2 演示版"
      type="warning"
      :closable="false"
      show-icon
      description="当前为 RuoYi 平台骨架，业务数据为演示占位；后续接入座位状态机、清收工单和证据链。"
    />

    <el-row :gutter="16" class="stat-row">
      <el-col :span="6" v-for="item in stats" :key="item.label">
        <el-card shadow="hover" class="stat-card">
          <div class="stat-value">{{ item.value }}</div>
          <div class="stat-label">{{ item.label }}</div>
          <div class="stat-note">{{ item.note }}</div>
        </el-card>
      </el-col>
    </el-row>

    <el-row :gutter="16">
      <el-col :span="14">
        <el-card shadow="never" class="panel">
          <template #header>
            <span>本周演示闭环</span>
          </template>
          <el-steps :active="4" finish-status="success" align-center>
            <el-step title="入馆/分配" />
            <el-step title="出馆保留" />
            <el-step title="扫描判定" />
            <el-step title="清收入柜" />
            <el-step title="通知/认领" />
          </el-steps>
          <div class="panel-tip">
            关键规则：绑定不随离馆重置；无主占用 24h 缓冲；清收必须管理员确认。
          </div>
        </el-card>
      </el-col>
      <el-col :span="10">
        <el-card shadow="never" class="panel">
          <template #header>
            <span>快速入口</span>
          </template>
          <div class="quick-list">
            <router-link class="quick-item" to="/system/user">用户与权限</router-link>
            <router-link class="quick-item" to="/system/role">角色管理</router-link>
            <router-link class="quick-item" to="/system/menu">菜单管理</router-link>
            <router-link class="quick-item" to="/tool/gen">代码生成</router-link>
          </div>
          <div class="panel-tip">
            第一周目标：座位地图、清收队列、工单详情三张页面可截图。
          </div>
        </el-card>
      </el-col>
    </el-row>
  </div>
</template>

<script setup>
const stats = [
  { label: '今日疑似占座', value: 3, note: '演示数据' },
  { label: '无主占用', value: 1, note: '优先清收候选' },
  { label: '待清收', value: 2, note: '等待管理员确认' },
  { label: '今日认领', value: 5, note: '演示数据' }
]
</script>

<style scoped>
.seat-dashboard {
  padding-top: 16px;
}
.stat-row {
  margin-top: 16px;
}
.stat-card {
  border-radius: 10px;
}
.stat-value {
  font-size: 34px;
  font-weight: 700;
  color: #c00000;
  line-height: 1.1;
}
.stat-label {
  margin-top: 8px;
  font-size: 14px;
  color: #1f2329;
}
.stat-note {
  margin-top: 4px;
  font-size: 12px;
  color: #8c8c8c;
}
.panel {
  margin-top: 16px;
  border-radius: 10px;
}
.panel-tip {
  margin-top: 18px;
  color: #595959;
  font-size: 13px;
  line-height: 1.7;
}
.quick-list {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 10px;
}
.quick-item {
  padding: 12px;
  border: 1px solid #ebeef5;
  border-radius: 8px;
  color: #1f4e79;
  text-decoration: none;
  background: #fafafa;
}
.quick-item:hover {
  border-color: #c00000;
  color: #c00000;
}
</style>
