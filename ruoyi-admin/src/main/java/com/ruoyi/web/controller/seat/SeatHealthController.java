package com.ruoyi.web.controller.seat;

import java.time.OffsetDateTime;
import java.util.LinkedHashMap;
import java.util.Map;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.ruoyi.common.annotation.Anonymous;
import com.ruoyi.common.core.domain.AjaxResult;

/**
 * 座位治理平台的最小健康检查，用于确认 ruoyi-seat 模块接入成功。
 */
@RestController
@RequestMapping("/seat")
public class SeatHealthController
{
    @Anonymous
    @GetMapping("/health")
    public AjaxResult health()
    {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("module", "ruoyi-seat");
        data.put("status", "UP");
        data.put("stage", "phase-2");
        data.put("time", OffsetDateTime.now().toString());
        return AjaxResult.success(data);
    }
}
