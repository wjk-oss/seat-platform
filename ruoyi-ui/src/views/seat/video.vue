<template>
  <div class="app-container seat-video-page">
    <SeatVideo />
  </div>
</template>

<script setup>
import SeatVideo from './SeatVideo.vue'
</script>

<style scoped>
.seat-video-page {
  padding-top: 16px;
  background: #f5f6f8;
  min-height: calc(100vh - 84px);
}
</style>
