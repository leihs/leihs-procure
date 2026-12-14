(ns leihs.procurement.run
  (:refer-clojure :exclude [str keyword])
  (:require [leihs.core.core :refer [keyword str presence]])
  (:require
   [clojure.pprint :refer [pprint]]
   [clojure.tools.cli :as cli :refer [parse-opts]]
   [clojure.tools.logging :as logging]
   [leihs.core.cli :refer [mask-secrets]]
   [leihs.core.db :as db]
   [leihs.core.http-server :as http-server]
   [leihs.core.json-protocol]
   [leihs.core.shutdown :as shutdown]
   [leihs.core.status :as status]
   [leihs.procurement.graphql :as graphql]
   [leihs.procurement.routes :as routes]
   [logbug.catcher :as catcher]
   [logbug.debug :as debug]
   [logbug.thrown :as thrown]))

(def HTTP-MAX-BODY
  "Max size of http body set to 24MB. Default of http-kit is 8MB.
   This is the maximum size of a single file upload."
  (* 1024 1024 24))

(defn run [options]
  (catcher/snatch
   {:return-fn (shutdown/run-return-fn options)}
   (logging/info "Invoking run with options: " (mask-secrets options))
   (shutdown/init options)
   (graphql/init)
   (let [status (status/init)]
     (db/init options (:health-check-registry status)))
   (let [http-handler (routes/init)]
     (http-server/start (assoc options :http-max-body HTTP-MAX-BODY)
                        http-handler))))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(def cli-options
  (concat
   [["-h" "--help"]
    shutdown/pid-file-option]
   (http-server/cli-options :default-http-port 3230)
   db/cli-options))

(defn main-usage [options-summary & more]
  (->> ["Leihs Procurement run "
        ""
        "usage: leihs-procurement run [<opts>] [<args>]"
        ""
        "Options:"
        options-summary
        ""
        ""
        (when more
          ["-------------------------------------------------------------------"
           (with-out-str (pprint more))
           "-------------------------------------------------------------------"])]
       flatten (clojure.string/join \newline)))

(defn main [gopts args]
  (let [{:keys [options arguments errors summary]}
        (cli/parse-opts args cli-options :in-order true)
        pass-on-args (->> [options (rest arguments)]
                          flatten (into []))
        options (merge gopts options)]
    (cond
      (:help options) (println (main-usage summary {:args args :options (mask-secrets options)}))
      :else (run options))))

