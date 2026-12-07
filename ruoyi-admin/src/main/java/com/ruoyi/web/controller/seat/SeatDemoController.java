package com.ruoyi.web.controller.seat;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import javax.sql.DataSource;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.ruoyi.common.annotation.Anonymous;
import com.ruoyi.common.core.domain.AjaxResult;

import jakarta.annotation.PostConstruct;

/**
 * 原型阶段只读看板 + 演示写操作：直接查/改演示库。
 * 写操作只用于演示，未接权限与正式审计策略。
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

    @PostMapping("/tickets/{id}/collect")
    @Transactional
    public AjaxResult collect(@PathVariable Long id)
    {
        List<Map<String, Object>> rows = jdbc.queryForList(
                "select id, seat_id, status, reader_id from ticket where id = ? for update", id);
        if (rows.isEmpty())
        {
            return AjaxResult.error("工单不存在");
        }
        Map<String, Object> ticket = rows.get(0);
        if (!"queued".equals(String.valueOf(ticket.get("status"))))
        {
            return AjaxResult.error("只有排队中的工单可以清收");
        }
        List<Map<String, Object>> lockers = jdbc.queryForList(
                "select id, code from locker where status = 'free' order by id limit 1");
        if (lockers.isEmpty())
        {
            return AjaxResult.error("没有空闲柜子");
        }
        Number seatId = (Number) ticket.get("seat_id");
        Number lockerId = (Number) lockers.get(0).get("id");
        jdbc.update("update ticket set status='collected', collected_at=now(), locker_id=?, operator_id=1, version=version+1 where id=? and status='queued'",
                lockerId, id);
        jdbc.update("update seat set status='collected', version=version+1 where id=?", seatId);
        jdbc.update("update locker set status='occupied', current_ticket_id=? where id=?", id, lockerId);
        audit("ticket.collect", "ticket", id.longValue(), "{\"status\":\"queued\"}", "{\"status\":\"collected\",\"lockerId\":" + lockerId + "}");
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("ticketId", id);
        data.put("status", "collected");
        data.put("lockerCode", lockers.get(0).get("code"));
        return AjaxResult.success(data);
    }

    @PostMapping("/tickets/{id}/cancel")
    @Transactional
    public AjaxResult cancel(@PathVariable Long id)
    {
        List<Map<String, Object>> rows = jdbc.queryForList(
                "select id, seat_id, status, reader_id from ticket where id = ? for update", id);
        if (rows.isEmpty())
        {
            return AjaxResult.error("工单不存在");
        }
        Map<String, Object> ticket = rows.get(0);
        if (!"queued".equals(String.valueOf(ticket.get("status"))))
        {
            return AjaxResult.error("只有排队中的工单可以撤销");
        }
        Number seatId = (Number) ticket.get("seat_id");
        String seatStatus = ticket.get("reader_id") == null ? "free" : "in_use";
        jdbc.update("update ticket set status='cancelled', version=version+1 where id=?", id);
        jdbc.update("update seat set status=?, version=version+1 where id=?", seatStatus, seatId);
        audit("ticket.cancel", "ticket", id.longValue(), "{\"status\":\"queued\"}", "{\"status\":\"cancelled\"}");
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("ticketId", id);
        data.put("status", "cancelled");
        data.put("seatStatus", seatStatus);
        return AjaxResult.success(data);
    }

    @PostMapping("/tickets/{id}/claim")
    @Transactional
    public AjaxResult claim(@PathVariable Long id)
    {
        List<Map<String, Object>> rows = jdbc.queryForList(
                "select id, seat_id, status, locker_id from ticket where id = ? for update", id);
        if (rows.isEmpty())
        {
            return AjaxResult.error("工单不存在");
        }
        Map<String, Object> ticket = rows.get(0);
        if (!"collected".equals(String.valueOf(ticket.get("status"))))
        {
            return AjaxResult.error("只有已清收的工单可以认领");
        }
        Number seatId = (Number) ticket.get("seat_id");
        Number lockerId = (Number) ticket.get("locker_id");
        jdbc.update("update ticket set status='claimed', claimed_at=now(), version=version+1 where id=?", id);
        jdbc.update("update seat set status='free', current_reader_id=null, current_occupancy_id=null, version=version+1 where id=?", seatId);
        if (lockerId != null)
        {
            jdbc.update("update locker set status='free', current_ticket_id=null where id=?", lockerId);
        }
        audit("ticket.claim", "ticket", id.longValue(), "{\"status\":\"collected\"}", "{\"status\":\"claimed\"}");
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("ticketId", id);
        data.put("status", "claimed");
        return AjaxResult.success(data);
    }

    private void audit(String action, String objectType, Long objectId, String before, String after)
    {
        jdbc.update("insert into audit_log(actor_type, actor_id, action, object_type, object_id, before_json, after_json) values('admin',1,?,?,?,?,?)",
                action, objectType, objectId, before, after);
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