(ns leihs.procurement.backend.html
  (:require
   [clojure.java.io :as io]
   [ring.util.response :refer [content-type response status]]))

(defn index-html-response
  []
  (-> "public/procure/client/index.html"
      io/resource
      slurp
      response
      (content-type "text/html")))

(defn not-found-handler
  [_]
  (-> (index-html-response)
      (status 404)))
