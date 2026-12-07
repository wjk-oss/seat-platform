package com.ruoyi.web.controller.seat;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import javax.sql.DataSource;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.ruoyi.common.annotation.Anonymous;
import com.ruoyi.common.core.domain.AjaxResult;

import jakarta.annotation.PostConstruct;

/**
 * 原型阶段只读看板接口：直接查演示库，不做写操作。
 */
@RestController
@RequestMapping("/seat/demo")
@Anonymous
public class SeatDemoController
{
    @Autowired
    private DataSource dataSource;

    private JdbcTemplate jdbc;

    @PostConstruct
    public void init()
    {
        jdbc = new JdbcTemplate(dataSource);
    }

    @GetMapping("/summary")
    public AjaxResult summary()
    {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("seatCount", jdbc.queryForObject("select count(*) from seat", Integer.class));
        data.put("queuedTickets", jdbc.queryForObject("select count(*) from ticket where status='queued'", Integer.class));
        data.put("collectedTickets", jdbc.queryForObject("select count(*) from ticket where status='collected'", Integer.class));
        data.put("pendingCollect", jdbc.queryForObject("select count(*) from seat where status in ('suspected','no_owner','pending_collection')", Integer.class));
        data.put("inUse", jdbc.queryForObject("select count(*) from seat where status='in_use'", Integer.class));
        return AjaxResult.success(data);
    }

    @GetMapping("/map")
    public AjaxResult map()
    {
        String sql = """
            select s.id as seatId, s.code, s.status, s.current_reader_id as currentReaderId,
                   coalesce(r.name, '') as readerName,
                   (select t.id from ticket t
                     where t.seat_id = s.id and t.status in ('queued','collected')
                     order by t.priority asc, t.id desc limit 1) as ticketId
              from seat s
              left join reader r on r.id = s.current_reader_id
             order by s.code
            """;
        List<Map<String, Object>> seats = jdbc.queryForList(sql);
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("area", "A区");
        data.put("camera", "A区演示摄像头");
        data.put("seats", seats);
        return AjaxResult.success(data);
    }

    @GetMapping("/tickets")
    public AjaxResult tickets()
    {
        String sql = """
            select t.id as ticketId, t.type, t.status, t.priority, t.reason,
                   t.detected_at as detectedAt, t.queued_at as queuedAt,
                   t.collected_at as collectedAt,
                   s.code as seatCode, s.status as seatStatus,
                   coalesce(r.name, '') as readerName,
                   coalesce(l.code, '') as lockerCode,
                   coalesce(t.notes, '') as notes
              from ticket t
              join seat s on s.id = t.seat_id
              left join reader r on r.id = t.reader_id
              left join locker l on l.id = t.locker_id
             order by case t.status when 'queued' then 0 when 'collected' then 1 else 2 end,
                      t.priority asc, t.id asc
            """;
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("items", jdbc.queryForList(sql));
        return AjaxResult.success(data);
    }
}
