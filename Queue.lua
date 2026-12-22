local _, BS = ...

-- Heavy work in small pieces: a job runs a moment each frame, until it's done, so nothing the addon does
-- makes a slow frame. Jobs run one after another; with none left, nothing runs at all.
--
-- A job is a function that calls Queue.Rest() wherever it may stop. Called outside a job, Rest does nothing,
-- so the same code can also run at once. (Not from inside Utils.Call or Utils.Protect: Lua 5.1 can't stop there.)
BS.Queue = {}

local Queue = BS.Queue
local BUDGET = 1.5 -- milliseconds a frame: a tenth of one at 60 frames a second

Queue.worst, Queue.spent, Queue.frames = 0, 0, 0 -- the longest frame, all of them, and how many

local jobs = {}
local running, deadline
local driver = CreateFrame("Frame")
driver:Hide()

local Clock = type(debugprofilestop) == "function" and debugprofilestop or function()
    return GetTime() * 1000
end

function Queue.Add(label, work)
    jobs[#jobs + 1] = { label = label, thread = coroutine.create(work) }
    driver:Show()
end

function Queue.Rest()
    if running and coroutine.running() == running and Clock() >= deadline then
        coroutine.yield()
    end
end

local function Work(budget)
    local start = Clock()
    deadline = start + budget
    while jobs[1] and Clock() < deadline do
        local job = jobs[1]
        running = job.thread
        local ok, err = coroutine.resume(job.thread)
        running = nil
        if not ok then
            BS.Utils.NoteError(job.label, err)
        end
        if coroutine.status(job.thread) == "dead" then
            table.remove(jobs, 1)
        end
    end
    return Clock() - start
end

driver:SetScript("OnUpdate", function(self)
    local took = Work(BUDGET)
    Queue.worst, Queue.spent, Queue.frames = math.max(Queue.worst, took), Queue.spent + took, Queue.frames + 1
    if not jobs[1] then
        self:Hide()
    end
end)

-- All that's left, at once: the player asked for something that needs it.
function Queue.Finish()
    if not running then
        Work(math.huge)
    end
end
